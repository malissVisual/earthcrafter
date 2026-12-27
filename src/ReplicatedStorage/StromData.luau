-- GAME LANGUAGE = ENGLISH: every text a player can see must be in English. See ServerScriptService.README_FOR_CLAUDE.
-- Strom vylepšení: všechny uzly, kde leží, kolik stojí a co dělají. Čte ho server i klient.
-- Id uzlu (třeba "dig_t1") se ukládá hráčům, proto se nesmí přejmenovat. Pořadí uzlů se měnit smí.
-- Část uzlů jsou posily, které nejsou vidět, ale při práci jsou cítit. Běží v ServerScriptService.Buffy.
local StromData = {}

StromData.UNIT = 105 -- jeden krok stromu v bodech obrazovky při zvětšení 1

-- Vlastnosti -----------------------------------------------------------------------------
-- base = hodnota bez vylepšení, show = jak se číslo ukáže hráči.
local function percent(value: number): string
	return `{math.round(value * 100)} %`
end
local function one(value: number): string
	return string.format("%.1f", value)
end
local function whole(value: number): string
	return tostring(math.round(value))
end
local function plus(value: number): string
	return `+{math.round(value)}`
end
local function plusPercent(value: number): string
	return `+{math.round(value * 100)} %`
end
local function minusPercent(value: number): string
	return `-{math.round(value * 100)} %`
end

-- Přání majitele (2026-12-27): hráč začíná slabý, ať hned cítí, co mu chybí, a každé vylepšení je znát.
StromData.STATS = {
	lopata = { name = "Dig size", base = 1.3, show = function(v) return string.format("%.2f", v) end },
	rychlost = { name = "Work speed", base = 0.9, show = percent },
	skala = { name = "Pickaxe size", base = 1.2, show = one },
	uder = { name = "Pickaxe power", base = 1, show = whole },
	batoh = { name = "Bag size", base = 80, show = whole },
	cena = { name = "Dirt price", base = 1, show = percent },
	prodej = { name = "Selling speed", base = 1, show = percent },
	ruda_sance = { name = "Ore chance", base = 1, show = percent },
	ruda_cena = { name = "Ore price", base = 1, show = percent },
	ruce = { name = "Hands carry", base = 3, show = whole },
	pokladani = { name = "Placing speed", base = 0.8, show = percent },
	dosah = { name = "Building reach", base = 15, show = whole },
	stul = { name = "Workbench power", base = 0.8, show = percent },
	boty = { name = "Walking speed", base = 13, show = one },
	skok = { name = "Jump height", base = 7.2, show = one },
	kbelik = { name = "Bucket counts as", base = 1, show = whole },
	dilek = { name = "Pay for building", base = 1, show = percent },
	hotovo = { name = "Finish bonus", base = 0, show = plus },
	-- Posily (Buffy). base 0 = hráč posilu nemá.
	serie = { name = "Dig streak", base = 0, show = plusPercent }, -- nejvyšší zrychlení práce při sérii úderů
	velky = { name = "Big dig", base = 0, show = function(v) return if v > 0 then `1 in {math.round(v)}` else "off" end }, -- každé kolikáté kopnutí je velké
	odpocinek = { name = "After a break", base = 0, show = function(v) return if v > 0 then "big dig" else "off" end },
	nesu = { name = "Loaded walk", base = 0, show = plusPercent }, -- rychlost chůze s materiálem v rukou
	lehke = { name = "Lighter loads", base = 0, show = percent }, -- jakou část zpomalení sprintu nákladem smaže
	sprint = { name = "Sprint", base = 0, show = plusPercent }, -- přičte se k násobku sprintu v BehClient
	zpet = { name = "Run back", base = 0, show = plusPercent }, -- po položení posledního kusu z rukou
	rytmus = { name = "Build rhythm", base = 0, show = plusPercent }, -- nejvyšší zrychlení při pokládání za sebou
	dvojice = { name = "Shared bench", base = 0, show = plusPercent }, -- síla úderu, když na stole dělají dva
	krok = { name = "Step done", base = 0, show = plusPercent }, -- rychlost po dokončení kroku stavby
	aura = { name = "Crew speed", base = 0, show = plusPercent }, -- práce vedle kamaráda, platí pro oba
	rada = { name = "Coin streak", base = 0, show = plusPercent }, -- nejvyšší přídavek k penězům při práci bez přestávky
	plny = { name = "Full bag", base = 0, show = plusPercent }, -- přídavek z ceny plného batohu
	remeslo = { name = "Bench pay", base = 1, show = percent },
	lehky = { name = "Empty bag run", base = 0, show = plusPercent }, -- po vysypání batohu
	dovoz = { name = "Full bag run", base = 0, show = plusPercent }, -- když je batoh skoro plný
	hadice = { name = "Machine reach", base = 0, show = plus },
	udusat = { name = "Dirt size", base = 0, show = minusPercent }, -- při plné sérii zabere hlína v batohu míň
} :: { [string]: { name: string, base: number, show: (number) -> string } }

-- Větve --------------------------------------------------------------------------------------
-- title = kde je velké jméno větve (v krocích od STARTu). Barvy jsou tlumené, ať strom nevypadá jako hračka (přání majitele).
StromData.BRANCHES = {
	dig = { name = "DIG", icon = "branch_dig", title = { -10.7, 5.6 }, color = Color3.fromRGB(226, 134, 66) },
	carry = { name = "CARRY", icon = "branch_carry", title = { 12, -5.6 }, color = Color3.fromRGB(96, 164, 214) },
	build = { name = "BUILD", icon = "branch_build", title = { -0.1, -10.7 }, color = Color3.fromRGB(132, 190, 96) },
	money = { name = "MONEY", icon = "branch_money", title = { -12, -5.5 }, color = Color3.fromRGB(228, 186, 82) },
	bag = { name = "BAG", icon = "giant_backpack", title = { 10.7, 5.6 }, color = Color3.fromRGB(170, 132, 214) },
}
StromData.BRANCH_ORDER = { "dig", "carry", "build", "money", "bag" } -- po směru hodinových ručiček

StromData.POINTS_PER_LEVEL = 1 -- kolik bodů dá každý nový level
StromData.START_POINTS = 0 -- žádný bod na začátku, první přijde za první dokončený krok stavby (přání majitele 2026-12-27, dřív 1)
StromData.POINTS_PER_STAGE = 1 -- bod za každý dokončený krok stavby (počítá StromServer, ukládá data.etapy)
-- Stupně (I, II, III): každý uzel kromě STARTu a velkých vrcholů větví jde koupit třikrát, každý stupeň přidá znovu.
StromData.MAX_RANK = 3
StromData.RANK_LEVELS = 2 -- každý další stupeň chce o tolik levelů víc než ten předchozí
StromData.ROMAN = { "I", "II", "III", "IV", "V" }
-- Dva kroky (přání majitele 2026-12-27): bod stupeň uzlu ODEMKNE, mince ho pak KOUPÍ. Účinek má jen koupený stupeň.
-- Cena v mincích = COINS_PER_LEVEL * level stupně, velké vrcholy (velikost 3) TIP_COINS * level zaokrouhleno na 500 (kolem 5000).
StromData.COINS_PER_LEVEL = 100
StromData.TIP_COINS = 250

-- Práce: dřív ji každý uzel chtěl odpracovat. Od 2026-12-27 nákup NEBLOKUJE (přání majitele: vylepšovat častěji),
-- jen se dál počítá a ukládá (Buffy, StromServer, atributy Prace_<větev>), kdyby se ještě hodila.
-- first a grow = kolik toho hráč zhruba udělá za jedno kolo na levelu 1 a o kolik víc s každým dalším levelem.
StromData.WORK = {
	dig = { text = "Dig %s blocks", first = 250, grow = 90 },
	carry = { text = "Carry pieces for %s steps", first = 220, grow = 45 },
	build = { text = "Place %s pieces", first = 45, grow = 9 },
	money = { text = "Earn $%s", first = 500, grow = 800 },
	bag = { text = "Empty %s dirt at the machine", first = 220, grow = 80 },
} :: { [string]: { text: string, first: number, grow: number } }
local WORK_CAP = 28 -- na tomhle levelu se otevírá poslední stavba, dál už kola větší nejsou

-- Kolik práce stojí uzel: na levelu 1 asi jedno kolo, pak čím dál víc. Velké uzly na konci větví ještě o polovinu víc.
local function workFor(branch: string?, level: number, size: number): number
	local def = branch and StromData.WORK[branch]
	if not def then
		return 0
	end
	local round = def.first + def.grow * (math.min(level, WORK_CAP) - 1)
	local exact = round * (1 + 1.5 * math.sqrt(level - 1)) * (if size >= 3 then 1.5 else 1)
	local step = if exact >= 10000 then 1000 elseif exact >= 1000 then 100 elseif exact >= 200 then 50 else 5
	return math.round(exact / step) * step
end

-- Místa na větvi: z čeho vyrůstá, velikost. Všechny větve mají stejná místa, kde přesně leží, říká POSITION.
-- L = vlevo, M = uprostřed, R = vpravo, s5 = vrchol větve. Kdo má víc rodičů, k tomu vede víc cest a stačí jedna z nich.
local SLOTS: { { any } } = {
	{ "s1", { "start" }, 1 },
	{ "s2L", { "s1" }, 1 },
	{ "s2R", { "s1" }, 1 },
	{ "s3L", { "s2L" }, 1 },
	{ "s3M", { "s2L", "s2R" }, 2 },
	{ "s3R", { "s2R" }, 1 },
	{ "s4A", { "s3L" }, 2 },
	{ "s4B", { "s3M" }, 2 },
	{ "s4C", { "s3M" }, 1 },
	{ "s4D", { "s3R" }, 1 },
	{ "s5L", { "s4B" }, 1 },
	{ "s5", { "s4B", "s4C" }, 3 },
	{ "s5R", { "s4C" }, 1 },
}

-- Kde místa leží, v krocích od STARTu (x doprava, y dolů). BUILD, CARRY a MONEY rostou do koruny, DIG a BAG jsou kořeny (přání majitele).
-- Čísla našel program tak, aby se uzly ani jména nikde nekryly. Po změně pustit overlap_check.js a znovu vyrenderovat obrázky
-- (blender/strom.py), protože větve a kořeny na obrázku vedou přesně tudy.
local POSITION: { [string]: { [string]: { number } } } = {
	dig = { s1 = { -2.48, 1.51 }, s2L = { -2.44, 3.28 }, s2R = { -5.03, 2.03 }, s3L = { -3.42, 5.03 }, s3M = { -4.51, 3.45 }, s3R = { -8.00, 1.58 }, s4A = { -3.60, 6.57 }, s4B = { -5.41, 5.01 }, s4C = { -6.72, 3.49 }, s4D = { -10.39, 1.59 }, s5L = { -6.48, 7.10 }, s5 = { -7.94, 5.48 }, s5R = { -8.97, 3.00 } },
	carry = { s1 = { 2.35, -2.34 }, s2L = { 2.65, -4.64 }, s2R = { 4.78, -2.39 }, s3L = { 3.87, -5.99 }, s3M = { 4.41, -4.13 }, s3R = { 7.30, -1.73 }, s4A = { 6.06, -7.76 }, s4B = { 6.28, -5.72 }, s4C = { 6.79, -3.68 }, s4D = { 9.36, -1.19 }, s5L = { 7.99, -7.50 }, s5 = { 8.72, -5.50 } },
	build = { s1 = { 0.34, -4.10 }, s2L = { -1.39, -4.70 }, s2R = { 1.50, -5.96 }, s3L = { -2.68, -6.15 }, s3M = { -0.76, -6.07 }, s3R = { 3.08, -7.48 }, s4A = { -3.75, -7.76 }, s4B = { -1.63, -7.52 }, s4C = { 0.60, -7.59 }, s4D = { 4.53, -8.62 }, s5L = { -2.96, -9.14 }, s5 = { -0.08, -9.14 }, s5R = { 2.61, -9.01 } },
	money = { s1 = { -2.52, -2.35 }, s2L = { -2.84, -4.11 }, s2R = { -4.71, -2.22 }, s3L = { -4.13, -5.54 }, s3M = { -4.38, -3.60 }, s3R = { -7.16, -1.57 }, s4A = { -5.29, -7.16 }, s4B = { -6.16, -5.69 }, s4C = { -6.62, -3.86 }, s4D = { -9.27, -1.19 }, s5L = { -7.54, -7.34 }, s5 = { -8.81, -5.39 }, s5R = { -8.63, -2.73 } },
	bag = { s1 = { 2.28, 1.47 }, s2L = { 2.14, 3.12 }, s2R = { 5.23, 1.77 }, s3L = { 3.35, 4.90 }, s3M = { 4.39, 3.38 }, s3R = { 8.01, 1.65 }, s4A = { 3.79, 6.84 }, s4B = { 5.28, 5.15 }, s4C = { 6.45, 3.62 }, s4D = { 10.27, 1.59 }, s5 = { 7.89, 5.47 } },
}

-- Obsah uzlů: místo = { id, level, cena v bodech za stupeň, jméno, ikona z ReplicatedStorage.Ikony, věta pro hráče, co přidá stupeň I, stupně? }.
-- Id se po vydání nesmí změnit. Věta má nejvýš 48 znaků, víc se na kartu nevejde.
-- Stupně: bez osmého pole přidá každý stupeň (II, III) totéž co stupeň I. { maxRank = 1 } = jen jeden stupeň,
-- { ranks = { {...}, {...} } } = co přidá stupeň II a III, když to nemá být pořád stejné.
-- Do levelu ~15 se na každém levelu otevře něco nového (uzel nebo další stupeň, viz RANK_LEVELS). První stupně přidávají hodně,
-- vůči slabému začátku (STATS base), aby je hráč hned poznal. Jen věci, které hráč při práci opravdu pozná (přání majitele).
local CONTENT: { [string]: { [string]: { any } } } = {
	dig = {
		s1 = { "t1", 1, 1, "Sharp Blade", "shovel", "A sharp shovel takes a bigger bite.", { lopata = 0.2 } },
		s2L = { "t2", 2, 1, "Quick Hands", "work_glove", "Dig and work faster.", { rychlost = 0.1 } },
		s2R = { "serie1", 3, 1, "Warm Up", "hot_pepper", "Keep digging and you get faster and faster.", { serie = 0.1 } },
		s3L = { "a1", 4, 1, "Bigger Bag", "bag", "Your bag holds more.", { batoh = 40 } },
		s3M = { "t3", 5, 1, "Copper Shovel", "copper_shovel", "Copper cuts deep.", { lopata = 0.2 } },
		s3R = { "velky1", 4, 1, "Power Dig", "branch_dig", "Every few digs take a double bite.", { velky = 8 }, { ranks = { { velky = -2 }, { velky = -1 } } } },
		s4A = { "a4", 9, 1, "Giant Backpack", "giant_backpack", "A backpack as big as a tent.", { batoh = 120 } },
		s4B = { "t4", 11, 1, "Strong Back", "strong_arm", "You never get tired of digging.", { rychlost = 0.1 } },
		s4C = { "b1", 7, 1, "Hard Tip", "pickaxe", "The pickaxe breaks a wider spot.", { skala = 0.3 } },
		s4D = { "odpocinek", 8, 1, "Fresh Start", "energy_drink", "A big dig is ready after every short break.", { odpocinek = 1, velky = -1 }, { ranks = { { velky = -1 }, { velky = -1 } } } },
		s5L = { "serie2", 14, 1, "In the Zone", "hot_pepper", "A long streak makes you even faster.", { serie = 0.05 } },
		s5 = { "t7", 18, 3, "MEGA SHOVEL", "diamond_shovel", "A diamond shovel that eats whole walls.", { lopata = 0.6 } },
		s5R = { "b4", 13, 1, "Rock Crusher", "rock_crusher", "Rocks break with a single hit.", { uder = 1 }, { maxRank = 1 } },
	},
	carry = {
		s1 = { "t1", 1, 1, "Strong Arms", "plank_stack", "Carry more pieces at once.", { ruce = 2 } },
		s2L = { "t2", 2, 1, "Light Shoes", "sneakers", "Walk faster.", { boty = 1.5 } },
		s2R = { "nesu1", 3, 1, "Steady Load", "branch_carry", "Walk faster with full hands.", { nesu = 0.05 } },
		s3L = { "zpet1", 4, 1, "Back for More", "sneakers", "Place your last piece and run back faster.", { zpet = 0.1 } },
		s3M = { "t3", 5, 1, "Good Grip", "plank_stack", "Nothing falls out of your hands.", { ruce = 2 } },
		s3R = { "lehke1", 6, 1, "Heavy Lifter", "strong_arm", "Stone and wood slow your sprint less.", { lehke = 0.2 } },
		s4A = { "beh1", 8, 1, "Sprinter", "sneakers", "Your sprint is faster.", { sprint = 0.05 } },
		s4B = { "t4", 10, 1, "Running Shoes", "boots", "Made for running back and forth.", { boty = 1.5 } },
		s4C = { "ruce4", 12, 1, "Pack Mule", "plank_stack", "One more bundle under your arm.", { ruce = 3 } },
		s4D = { "nesu2", 12, 1, "Perfect Balance", "branch_carry", "A full load feels like nothing.", { nesu = 0.05 } },
		s5L = { "beh2", 15, 1, "Marathon Legs", "boots", "An even faster sprint.", { sprint = 0.05 } },
		s5 = { "t7", 20, 3, "SUPER STRENGTH", "super_strength", "Carry a whole pile in your bare hands.", { ruce = 15 } },
	},
	build = {
		s1 = { "t1", 1, 1, "Nimble Fingers", "trowel", "Place pieces faster.", { pokladani = 0.2 } },
		s2L = { "a1", 2, 1, "Sharp Saw", "saw", "Workbench jobs need fewer hits.", { stul = 0.25 } },
		s2R = { "t2", 2, 1, "Long Arms", "tape_measure", "Build from farther away.", { dosah = 1 } },
		s3L = { "dvojice", 6, 1, "Two Carpenters", "workbench", "Work at one bench with a friend. It goes faster.", { dvojice = 0.2 } },
		s3M = { "rytmus1", 3, 1, "Good Rhythm", "hammer", "Place piece after piece and you speed up.", { rytmus = 0.1 } },
		s3R = { "t3", 5, 1, "Fast Placer", "trowel", "No more waiting between pieces.", { pokladani = 0.2 } },
		s4A = { "a4", 14, 1, "Master Workshop", "workshop", "Wood and stone almost cut themselves.", { stul = 0.7 } },
		s4B = { "krok", 7, 1, "Job Well Done", "fireworks", "Finish a step and run faster for a moment.", { krok = 0.1 } },
		s4C = { "rytmus2", 9, 1, "Building Flow", "hammer", "Your rhythm gets much faster.", { rytmus = 0.1 } },
		s4D = { "b1", 6, 1, "Bigger Bucket", "bucket", "One bucket brings more water.", { kbelik = 1 } },
		s5L = { "aura", 15, 1, "Crew Leader", "team_spirit", "You and the friends next to you work faster.", { aura = 0.05 } },
		s5 = { "t7", 22, 3, "SPEED BUILDER", "crane", "Place pieces as fast as you can click.", { pokladani = 0.6 } },
		s5R = { "t4", 11, 1, "Longer Arms", "tape_measure", "Reach the other side of the pool.", { dosah = 2 } },
	},
	money = {
		s1 = { "t1", 1, 1, "Clean Dirt", "price_tag", "Dirt and rocks pay more.", { cena = 0.1 } },
		s2L = { "a1", 3, 1, "Bonus Pay", "contract", "More coins for every piece you place.", { dilek = 0.1 } },
		s2R = { "t2", 2, 1, "Wide Funnel", "funnel", "The machine empties your bag faster.", { prodej = 0.2 } },
		s3L = { "rada1", 4, 1, "Coin Streak", "coins", "Keep working and your pay grows.", { rada = 0.05 } },
		s3M = { "t3", 5, 1, "Good Deal", "price_tag", "A better price for everything you dig.", { cena = 0.1 } },
		s3R = { "plny", 6, 1, "Full Load", "branch_money", "Sell a full bag and get a bonus.", { plny = 0.05 } },
		s4A = { "a4", 16, 1, "Golden Hammer", "golden_hammer", "Every piece is worth much more.", { dilek = 0.25 } },
		s4B = { "rada2", 10, 1, "Hot Streak", "coins", "The longer you work, the better you earn.", { rada = 0.05 } },
		s4C = { "t4", 11, 1, "Turbo Machine", "funnel", "Selling goes much faster.", { prodej = 0.5 } },
		s4D = { "b1", 7, 1, "Big Tipper", "money_sack", "Extra coins when the building is done.", { hotovo = 200 } },
		s5L = { "remeslo", 17, 1, "Paid Craft", "workbench", "Workbench hits pay more.", { remeslo = 0.35 } },
		s5 = { "t7", 25, 3, "DIRT TYCOON", "dirt_tycoon", "Everyone wants to buy your dirt.", { cena = 0.5 } },
		s5R = { "ruda", 18, 1, "Gem Buyer", "gem", "Shiny rocks pay more.", { ruda_cena = 0.2 } },
	},
	bag = {
		s1 = { "t1", 1, 1, "Extra Pocket", "bag", "A lot more room for dirt.", { batoh = 40 } },
		s2L = { "t2", 2, 1, "Side Pouches", "bag", "Dirt fits on the sides too.", { batoh = 40 } },
		s2R = { "a1", 3, 1, "Quick Zip", "funnel", "Your bag empties faster at the machine.", { prodej = 0.2 } },
		s3L = { "dovoz1", 6, 1, "Rush Delivery", "boots", "Run faster when your bag is almost full.", { dovoz = 0.05 } },
		s3M = { "t3", 5, 1, "Hiking Backpack", "giant_backpack", "Made for long digging trips.", { batoh = 80 } },
		s3R = { "lehky", 4, 1, "Light Feet", "sneakers", "Empty your bag and run back faster.", { lehky = 0.1 } },
		s4A = { "dovoz2", 13, 1, "Strong Straps", "strong_arm", "A full bag makes you even faster.", { dovoz = 0.05 } },
		s4B = { "t4", 11, 1, "Iron Frame", "giant_backpack", "Heavy dirt? No problem.", { batoh = 120 } },
		s4C = { "udusat", 10, 1, "Packed Dirt", "branch_dig", "On a full streak, dirt takes less room.", { udusat = 0.07 } },
		s4D = { "hadice", 8, 1, "Long Hose", "funnel", "The machine empties your bag from farther away.", { hadice = 2 } },
		s5 = { "t7", 20, 3, "BOTTOMLESS BAG", "giant_backpack", "Nobody has ever seen the bottom.", { batoh = 800 } },
	},
}

-- Sestavení ------------------------------------------------------------------------------------
export type Node = {
	index: number,
	id: string,
	branch: string?,
	name: string,
	icon: string, -- id v ReplicatedStorage.Ikony
	text: string,
	effects: { [string]: number }, -- co přidá stupeň I
	rankEffects: { { [string]: number } }, -- co přidá každý stupeň, [1] = effects
	maxRank: number, -- kolik stupňů jde koupit (START a velké vrcholy 1, ostatní 3)
	price: number, -- v bodech za jeden stupeň
	work: number, -- kolik práce ve své větvi, viz StromData.WORK (už nic neblokuje)
	level: number, -- od kterého levelu jde koupit stupeň I, další stupně viz StromData.levelFor
	size: number, -- 0 = START, 1 malý, 2 střední, 3 velký
	position: Vector2,
	color: Color3,
	links: { string },
}
StromData.SIZES = { [0] = 156, [1] = 74, [2] = 94, [3] = 130 }
StromData.NODES = {} :: { Node }
StromData.BY_ID = {} :: { [string]: Node }
StromData.EDGES = {} :: { { string } }

local function add(id: string, branch: string?, content: { any }, place: { number }, size: number, color: Color3)
	local extra = content[8] or {}
	local maxRank = if size == 0 or size >= 3 then 1 else extra.maxRank or StromData.MAX_RANK
	local rankEffects = { content[7] }
	for rank = 2, maxRank do
		rankEffects[rank] = if extra.ranks then extra.ranks[rank - 1] else content[7]
	end
	local node: Node = {
		index = #StromData.NODES + 1,
		id = id,
		branch = branch,
		name = content[4],
		icon = content[5],
		text = content[6],
		effects = content[7],
		rankEffects = rankEffects,
		maxRank = maxRank,
		price = content[3],
		level = content[2],
		work = workFor(branch, content[2], size),
		size = size,
		position = Vector2.new(place[1], place[2]) * StromData.UNIT,
		color = color,
		links = {},
	}
	table.insert(StromData.NODES, node)
	StromData.BY_ID[id] = node
end

local function link(a: string, b: string)
	table.insert(StromData.EDGES, { a, b })
	table.insert(StromData.BY_ID[a].links, b)
	table.insert(StromData.BY_ID[b].links, a)
end

add("start", nil, { "start", 1, 0, "START", "start", "Your tree starts here. Pick a branch!", {} }, { 0, 0 }, 0, Color3.fromRGB(250, 241, 220))
for _, branchId in StromData.BRANCH_ORDER do
	local branch = StromData.BRANCHES[branchId]
	local idOf: { [string]: string } = { start = "start" } -- místo -> id uzlu
	for _, slot in SLOTS do
		local content = CONTENT[branchId][slot[1]]
		if content then
			local id = `{branchId}_{content[1]}`
			idOf[slot[1]] = id
			add(id, branchId, content, POSITION[branchId][slot[1]], slot[3], branch.color)
			for _, parent in slot[2] do
				link(idOf[parent], id)
			end
		end
	end
end

-- Kudy vede větev mezi dvěma uzly: body křivky od a k b. Od STARTu jde kmenem nahoru, nebo hlavním kořenem dolů.
-- Stejnou křivku má i obrázek stromu, proto se po změně musí znovu vyrenderovat.
StromData.CURVE = 10 -- z kolika rovných kousků je
function StromData.curve(a: Node, b: Node): { Vector2 }
	local unit = StromData.UNIT
	local above = a.position.Y + b.position.Y < 0
	local function direction(node: Node): (number, number)
		if node.id == "start" then
			return 0, if above then -1 else 1
		end
		local x, y = node.position.X, node.position.Y - (if above then -1.9 else 0.6) * unit
		local length = math.sqrt(x * x + y * y)
		return x / length, y / length
	end
	local ax, ay = direction(a)
	local bx, by = direction(b)
	local x1, y1, x4, y4 = a.position.X, a.position.Y, b.position.X, b.position.Y
	local length = math.sqrt((x4 - x1) ^ 2 + (y4 - y1) ^ 2)
	local first, last = length * (if a.id == "start" then 0.62 else 0.36), length * 0.36
	local x2, y2, x3, y3 = x1 + ax * first, y1 + ay * first, x4 - bx * last, y4 - by * last
	local points = {}
	for step = 0, StromData.CURVE do
		local t = step / StromData.CURVE
		local k1, k2, k3, k4 = (1 - t) ^ 3, 3 * t * (1 - t) ^ 2, 3 * t * t * (1 - t), t ^ 3
		table.insert(points, Vector2.new(x1 * k1 + x2 * k2 + x3 * k3 + x4 * k4, y1 * k1 + y2 * k2 + y3 * k3 + y4 * k4))
	end
	return points
end

-- Co hráč vlastní --------------------------------------------------------------------------------
-- V atributu "Strom" je pro každé čtyři uzly jeden znak 0-f (uzel má aspoň stupeň I). START vlastní každý.
-- Stupně II a III jsou zvlášť v atributu "StromRanky" ("dig_t1:2,carry_t1:3", jen stupně od 2), ukládá je StromServer (data.ranky).
function StromData.encode(owned: { [string]: boolean }): string
	local digits = {}
	for first = 1, #StromData.NODES, 4 do
		local digit = 0
		for bit = 0, 3 do
			local node = StromData.NODES[first + bit]
			if node and owned[node.id] then
				digit += 2 ^ bit
			end
		end
		table.insert(digits, string.format("%x", digit))
	end
	return table.concat(digits)
end

function StromData.decode(text: string?): { [string]: boolean }
	local owned = { start = true }
	for index = 1, #(text or "") do
		local digit = tonumber(string.sub(text :: string, index, index), 16) or 0
		for bit = 0, 3 do
			local node = StromData.NODES[(index - 1) * 4 + bit + 1]
			if node and bit32.extract(digit, bit) == 1 then
				owned[node.id] = true
			end
		end
	end
	return owned
end

-- Stupně: { [id] = 2 nebo 3 } <-> "dig_t1:2,carry_t1:3". Stupeň 1 se nepíše, ten je v "Strom".
function StromData.encodeRanks(ranks: { [string]: number }?): string
	local list = {}
	for _, node in StromData.NODES do
		local rank = ranks and ranks[node.id]
		if rank and rank >= 2 then
			table.insert(list, `{node.id}:{math.min(rank, node.maxRank)}`)
		end
	end
	return table.concat(list, ",")
end

function StromData.decodeRanks(text: string?): { [string]: number }
	local ranks = {}
	for _, pair in string.split(text or "", ",") do
		local id, rank = string.match(pair, "^([%w_]+):(%d+)$")
		local node = id and StromData.BY_ID[id]
		if node and node.maxRank >= 2 then
			ranks[id :: string] = math.clamp(tonumber(rank) :: number, 1, node.maxRank)
		end
	end
	return ranks
end

-- Uložená data: data.ranky = { [id] = stupeň }. Neznámá jména se přeskočí.
function StromData.ranksFromTable(data: any): { [string]: number }
	local ranks = {}
	if typeof(data) == "table" then
		for id, rank in data do
			local node = typeof(id) == "string" and StromData.BY_ID[id]
			if node and typeof(rank) == "number" and rank >= 2 then
				ranks[id] = math.clamp(math.floor(rank), 1, node.maxRank)
			end
		end
	end
	return ranks
end

-- Stupeň uzlu: 0 = nemá, 1..maxRank.
function StromData.rankOf(owned: { [string]: boolean }, ranks: { [string]: number }?, id: string): number
	if not owned[id] then
		return 0
	end
	local node = StromData.BY_ID[id]
	return math.clamp((ranks and ranks[id]) or 1, 1, if node then node.maxRank else 1)
end

-- Od kterého levelu jde koupit daný stupeň uzlu.
function StromData.levelFor(node: Node, rank: number): number
	return node.level + (math.max(rank, 1) - 1) * StromData.RANK_LEVELS
end

-- Cena stupně v mincích (koupě po odemčení bodem).
function StromData.coinPrice(node: Node, rank: number): number
	local level = StromData.levelFor(node, rank)
	if node.size >= 3 then
		return math.round(level * StromData.TIP_COINS / 500) * 500
	end
	return math.round(level * StromData.COINS_PER_LEVEL / 50) * 50
end

-- Odemčené, ale ještě nekoupené stupně: { [id] = stupeň } <-> "dig_t1:2,carry_s1:1" (atribut StromOdemceno, data.odemceno).
-- Píše se jen stupeň, který je o jeden nad koupeným. Všechno koupené je odemčené samo.
function StromData.encodeUnlocked(unlocked: { [string]: number }?): string
	local list = {}
	for _, node in StromData.NODES do
		local rank = unlocked and unlocked[node.id]
		if rank and rank >= 1 then
			table.insert(list, `{node.id}:{math.min(rank, node.maxRank)}`)
		end
	end
	return table.concat(list, ",")
end

function StromData.decodeUnlocked(text: string?): { [string]: number }
	local unlocked = {}
	for _, pair in string.split(text or "", ",") do
		local id, rank = string.match(pair, "^([%w_]+):(%d+)$")
		local node = id and StromData.BY_ID[id]
		if node and node.id ~= "start" then
			unlocked[id :: string] = math.clamp(tonumber(rank) :: number, 1, node.maxRank)
		end
	end
	return unlocked
end

-- Uložená data (data.odemceno). Nechá jen stupně o jeden nad koupeným, ostatní jsou neplatné.
function StromData.unlockedFromTable(data: any, owned: { [string]: boolean }, ranks: { [string]: number }?): { [string]: number }
	local unlocked = {}
	if typeof(data) == "table" then
		for id, rank in data do
			local node = typeof(id) == "string" and StromData.BY_ID[id]
			if node and node.id ~= "start" and typeof(rank) == "number" then
				local bought = StromData.rankOf(owned, ranks, id)
				if math.floor(rank) == bought + 1 and bought < node.maxRank then
					unlocked[id] = bought + 1
				end
			end
		end
	end
	return unlocked
end

-- Nejvyšší odemčený stupeň: koupený, nebo o jeden víc, když je odemčený a čeká na mince.
function StromData.unlockedRank(owned: { [string]: boolean }, ranks: { [string]: number }?, unlocked: { [string]: number }?, id: string): number
	local bought = StromData.rankOf(owned, ranks, id)
	local waiting = unlocked and unlocked[id]
	return if waiting and waiting == bought + 1 then waiting else bought
end

-- Do uložených dat jdou jména uzlů, aby strom šel později přestavět. Neznámá jména se přeskočí.
function StromData.toList(owned: { [string]: boolean }): { string }
	local list = {}
	for _, node in StromData.NODES do
		if owned[node.id] and node.id ~= "start" then
			table.insert(list, node.id)
		end
	end
	return list
end

function StromData.fromList(list: any): { [string]: boolean }
	local owned = { start = true }
	if typeof(list) == "table" then
		for _, id in list do
			if typeof(id) == "string" and StromData.BY_ID[id] then
				owned[id] = true
			end
		end
	end
	return owned
end

-- Sečte uzly i se stupni. Vlastnosti začínají na base. ranks = nil znamená všechno na stupni I (staré volání).
function StromData.sum(owned: { [string]: boolean }, ranks: { [string]: number }?): { [string]: number }
	local values = {}
	for id, stat in StromData.STATS do
		values[id] = stat.base
	end
	for id in owned do
		local node = StromData.BY_ID[id]
		if node then
			for rank = 1, StromData.rankOf(owned, ranks, id) do
				for stat, amount in node.rankEffects[rank] or node.effects do
					values[stat] += amount
				end
			end
		end
	end
	if values.velky > 0 then
		values.velky = math.max(values.velky, 2) -- nejvýš každé druhé kopnutí je velké
	end
	return values
end

-- Uzel, který hráč ještě nemá a sousedí s něčím, co má (stupeň I jde koupit).
function StromData.isOpen(owned: { [string]: boolean }, node: Node): boolean
	if owned[node.id] then
		return false
	end
	for _, id in node.links do
		if owned[id] then
			return true
		end
	end
	return false
end

-- Který stupeň uzlu by se koupil teď, nebo nil (už má všechny, nebo uzel ještě není na řadě). Level a body se tu nehlídají.
function StromData.nextRank(owned: { [string]: boolean }, ranks: { [string]: number }?, node: Node): number?
	if node.id == "start" then
		return nil
	elseif owned[node.id] then
		local rank = StromData.rankOf(owned, ranks, node.id)
		return if rank < node.maxRank then rank + 1 else nil
	end
	return if StromData.isOpen(owned, node) then 1 else nil
end

-- Otevře se na tomhle levelu něco nového ve stromu (uzel nebo další stupeň)?
function StromData.unlocksAt(level: number): boolean
	if level <= 1 then
		return false
	end
	for _, node in StromData.NODES do
		for rank = 1, node.maxRank do
			if node.id ~= "start" and StromData.levelFor(node, rank) == level then
				return true
			end
		end
	end
	return false
end

-- 12500 -> "12,500"
local function commas(value: number): string
	local text = tostring(math.floor(value))
	return (string.gsub(string.reverse((string.gsub(string.reverse(text), "(%d%d%d)", "%1,"))), "^,", ""))
end
StromData.commas = commas

-- Úkol uzlu pro hráče: "Dig 1,200 blocks" (už nic neblokuje, viz WORK)
function StromData.workText(node: Node): string
	return if node.branch then string.format(StromData.WORK[node.branch].text, commas(node.work)) else ""
end

-- Kolik práce už spotřebovaly koupené uzly větve.
function StromData.workSpent(owned: { [string]: boolean }, branch: string): number
	local spent = 0
	for id in owned do
		local node = StromData.BY_ID[id]
		if node and node.branch == branch then
			spent += node.work
		end
	end
	return spent
end

-- Kolik z úkolu uzlu je hotovo. done = všechno, co hráč v téhle větvi kdy udělal.
function StromData.workOn(owned: { [string]: boolean }, node: Node, done: number): number
	return if node.branch then math.clamp(math.floor(done - StromData.workSpent(owned, node.branch)), 0, node.work) else 0
end

-- Kolik bodů hráči zbývá. Nikde se neukládají, počítají se z levelu, z hotových kroků staveb a z toho, co už za ně koupil.
-- free = uzly koupené dřív za peníze, jejich stupeň I body nestojí. extra = body vyhrané ve spinu nebo z kódu.
-- ranks = stupně II a III (každý stojí node.price), stages = kolik kroků staveb hráč dokončil (data.etapy).
-- unlocked = odemčené a nekoupené stupně: body se platí za ODEMČENÍ, takže se počítají i ty.
function StromData.pointsLeft(owned: { [string]: boolean }, level: number, free: { [string]: boolean }, extra: number, ranks: { [string]: number }?, stages: number?, unlocked: { [string]: number }?): number
	local left = StromData.START_POINTS + (level - 1) * StromData.POINTS_PER_LEVEL + extra + (stages or 0) * StromData.POINTS_PER_STAGE
	for _, node in StromData.NODES do
		local rank = StromData.unlockedRank(owned, ranks, unlocked, node.id)
		if rank > 0 then
			left -= node.price * (rank - (if free[node.id] and owned[node.id] then 1 else 0))
		end
	end
	return math.max(0, left)
end

-- Nejlevnější uzel (nebo jeho další stupeň), který jde teď koupit a zlepší danou vlastnost.
function StromData.cheapest(owned: { [string]: boolean }, stat: string, ranks: { [string]: number }?): Node?
	local best: Node? = nil
	for _, node in StromData.NODES do
		local rank = StromData.nextRank(owned, ranks, node)
		if rank and (node.rankEffects[rank] or node.effects)[stat] and (not best or node.price < best.price) then
			best = node
		end
	end
	return best
end

return StromData
