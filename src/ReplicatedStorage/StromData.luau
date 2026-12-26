-- GAME LANGUAGE = ENGLISH: every text a player can see must be in English. See ServerScriptService.README_FOR_CLAUDE.
-- Strom vylepšení: všechny uzly, kde leží, kolik stojí a co dělají. Čte ho server i klient.
-- Id uzlu (třeba "dig_t1") se ukládá hráčům, proto se nesmí přejmenovat. Pořadí uzlů se měnit smí.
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

StromData.STATS = {
	lopata = { name = "Dig size", base = 2, show = function(v) return string.format("%.2f", v) end },
	rychlost = { name = "Work speed", base = 1, show = percent },
	skala = { name = "Pickaxe size", base = 1.6, show = one },
	uder = { name = "Pickaxe power", base = 1, show = whole },
	batoh = { name = "Bag size", base = 250, show = whole },
	cena = { name = "Sell price", base = 1, show = percent },
	prodej = { name = "Selling speed", base = 1, show = percent },
	ruda_sance = { name = "Ore chance", base = 1, show = percent },
	ruda_cena = { name = "Ore price", base = 1, show = percent },
	ruce = { name = "Hands carry", base = 12, show = whole },
	kolecko = { name = "Wheelbarrow holds", base = 25, show = whole },
	pokladani = { name = "Placing speed", base = 1, show = percent },
	dosah = { name = "Building reach", base = 15, show = whole },
	stul = { name = "Workbench power", base = 1, show = percent },
	boty = { name = "Walking speed", base = 16, show = one },
	skok = { name = "Jump height", base = 7.2, show = one },
	kbelik = { name = "Bucket counts as", base = 1, show = whole },
	dilek = { name = "Pay for building", base = 1, show = percent },
	hotovo = { name = "Finish bonus", base = 0, show = plus },
} :: { [string]: { name: string, base: number, show: (number) -> string } }

-- Větve --------------------------------------------------------------------------------------
StromData.BRANCHES = {
	dig = { name = "DIG", icon = "branch_dig", angle = -90, color = Color3.fromRGB(255, 138, 52) },
	carry = { name = "CARRY", icon = "branch_carry", angle = -18, color = Color3.fromRGB(78, 178, 255) },
	build = { name = "BUILD", icon = "branch_build", angle = 54, color = Color3.fromRGB(110, 214, 92) },
	money = { name = "MONEY", icon = "branch_money", angle = 126, color = Color3.fromRGB(255, 208, 56) },
	bag = { name = "BAG", icon = "giant_backpack", angle = 198, color = Color3.fromRGB(190, 130, 255) },
}
StromData.BRANCH_ORDER = { "dig", "carry", "build", "money", "bag" } -- po směru hodinových ručiček

StromData.POINTS_PER_LEVEL = 1 -- kolik bodů dá každý nový level

-- Místa na větvi: vzdálenost od středu, odklon ve stupních, z čeho vyrůstá, velikost.
-- t = hlavní větev, a = odbočka doleva, b = odbočka doprava.
local SLOTS = {
	{ "t1", 1.8, 0, "start", 1 },
	{ "t2", 3.05, 4, "t1", 1 },
	{ "t3", 4.3, -3, "t2", 2 },
	{ "t4", 5.6, 3, "t3", 2 },
	{ "t7", 7.1, 0, "t4", 3 },
	{ "a1", 3.9, -27, "t2", 1 },
	{ "a4", 5.5, -30, "a1", 3 },
	{ "b1", 5.3, 22, "t3", 1 },
	{ "b4", 6.8, 24, "b1", 3 },
}

-- Od kterého levelu jde místo na větvi koupit. Celou větev tak může mít hráč až na levelu 50.
local LEVELS = { t1 = 1, t2 = 5, a1 = 10, t3 = 15, b1 = 20, t4 = 25, a4 = 30, b4 = 40, t7 = 50 }

-- Obsah uzlů: jméno, ikona z ReplicatedStorage.Ikony, věta pro hráče, co přidá, cena v bodech.
-- Body jsou za levely. Většina věcí stojí 1, lepší 2 a nejlepší na konci větve 4.
-- Strom je schválně malý: jen věci, které hráč při práci opravdu pozná.
local CONTENT: { [string]: { [string]: { any } } } = {
	dig = {
		t1 = { "Sharp Blade", "shovel", "A sharp shovel takes a bigger bite.", { lopata = 0.25 }, 1 },
		t2 = { "Quick Hands", "work_glove", "Dig and work faster.", { rychlost = 0.2 }, 1 },
		t3 = { "Copper Shovel", "copper_shovel", "Copper cuts deep.", { lopata = 0.4 }, 1 },
		t4 = { "Strong Back", "strong_arm", "You never get tired of digging.", { rychlost = 0.35 }, 2 },
		t7 = { "MEGA SHOVEL", "diamond_shovel", "A diamond shovel that eats whole walls.", { lopata = 0.7 }, 4 },
		a1 = { "Bigger Bag", "bag", "Your bag holds more.", { batoh = 150 }, 1 },
		a4 = { "GIANT BACKPACK", "giant_backpack", "A backpack as big as a tent.", { batoh = 500 }, 2 },
		b1 = { "Hard Tip", "pickaxe", "The pickaxe breaks a wider spot.", { skala = 0.5 }, 1 },
		b4 = { "ROCK CRUSHER", "rock_crusher", "Rocks break with a single hit.", { uder = 1 }, 2 },
	},
	carry = {
		t1 = { "Strong Arms", "plank_stack", "Carry more pieces at once.", { ruce = 4 }, 1 },
		t2 = { "Light Shoes", "sneakers", "Walk faster.", { boty = 2 }, 1 },
		t3 = { "Good Grip", "plank_stack", "Nothing falls out of your hands.", { ruce = 8 }, 1 },
		t4 = { "Running Shoes", "boots", "Made for running back and forth.", { boty = 4 }, 2 },
		t7 = { "SUPER STRENGTH", "super_strength", "Carry a whole pile in your bare hands.", { ruce = 20 }, 4 },
		a1 = { "Higher Sides", "wheelbarrow", "The wheelbarrow takes more.", { kolecko = 25 }, 1 },
		a4 = { "MONSTER WHEELBARROW", "monster_wheelbarrow", "One ride and the pile is gone.", { kolecko = 75 }, 2 },
	},
	build = {
		t1 = { "Nimble Fingers", "trowel", "Place pieces faster.", { pokladani = 0.25 }, 1 },
		t2 = { "Long Arms", "tape_measure", "Build from farther away.", { dosah = 3 }, 1 },
		t3 = { "Fast Placer", "trowel", "No more waiting between pieces.", { pokladani = 0.5 }, 1 },
		t4 = { "Longer Arms", "tape_measure", "Reach the other side of the pool.", { dosah = 5 }, 2 },
		t7 = { "SPEED BUILDER", "crane", "Place pieces as fast as you can click.", { pokladani = 1 }, 4 },
		a1 = { "Sharp Saw", "saw", "Workbench jobs need fewer hits.", { stul = 0.5 }, 1 },
		a4 = { "MASTER WORKSHOP", "workshop", "Wood and stone almost cut themselves.", { stul = 2.5 }, 2 },
		b1 = { "Bigger Bucket", "bucket", "One bucket brings as much water as two.", { kbelik = 1 }, 1 },
	},
	money = {
		t1 = { "Clean Dirt", "price_tag", "The machine pays more.", { cena = 0.1 }, 1 },
		t2 = { "Wide Funnel", "funnel", "The machine empties your bag faster.", { prodej = 0.5 }, 1 },
		t3 = { "Good Deal", "price_tag", "A better price for everything you dig.", { cena = 0.25 }, 1 },
		t4 = { "Turbo Machine", "funnel", "Selling takes a second.", { prodej = 1.5 }, 2 },
		t7 = { "DIRT TYCOON", "dirt_tycoon", "Everyone wants to buy your dirt.", { cena = 0.65 }, 4 },
		a1 = { "Bonus Pay", "contract", "More coins for every piece you place.", { dilek = 0.25 }, 1 },
		a4 = { "GOLDEN HAMMER", "golden_hammer", "Every piece is worth much more.", { dilek = 0.75 }, 2 },
		b1 = { "Big Tipper", "money_sack", "Extra coins when the building is done.", { hotovo = 500 }, 1 },
	},
	bag = {
		t1 = { "Extra Pocket", "bag", "A little more room for dirt.", { batoh = 100 }, 1 },
		t2 = { "Side Pouches", "bag", "Dirt fits on the sides too.", { batoh = 150 }, 1 },
		t3 = { "Hiking Backpack", "giant_backpack", "Made for long digging trips.", { batoh = 300 }, 1 },
		t4 = { "Iron Frame", "giant_backpack", "Heavy dirt? No problem.", { batoh = 450 }, 2 },
		t7 = { "BOTTOMLESS BAG", "giant_backpack", "Nobody has ever seen the bottom.", { batoh = 1000 }, 4 },
		a1 = { "Quick Zip", "funnel", "Your bag empties faster at the machine.", { prodej = 0.5 }, 1 },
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
	effects: { [string]: number },
	price: number, -- v bodech z levelů
	level: number, -- od kterého levelu jde koupit
	size: number, -- 0 = START, 1 malý, 2 střední, 3 velký
	position: Vector2,
	color: Color3,
	links: { string },
}
StromData.SIZES = { [0] = 156, [1] = 74, [2] = 94, [3] = 130 }
StromData.NODES = {} :: { Node }
StromData.BY_ID = {} :: { [string]: Node }
StromData.EDGES = {} :: { { string } }

local function add(id: string, branch: string?, content: { any }, distance: number, angle: number, size: number, color: Color3, level: number)
	-- Větve se lehce stáčejí, aby strom nevypadal jako hvězda z pravítka.
	local direction = math.rad(angle + distance * 1.6)
	local node: Node = {
		index = #StromData.NODES + 1,
		id = id,
		branch = branch,
		name = content[1],
		icon = content[2],
		text = content[3],
		effects = content[4],
		price = content[5],
		level = level,
		size = size,
		position = Vector2.new(math.cos(direction), math.sin(direction)) * distance * StromData.UNIT,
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

add("start", nil, { "START", "start", "Your tree starts here. Pick a branch!", {}, 0 }, 0, 0, 0, Color3.fromRGB(250, 241, 220), 1)
for _, branchId in StromData.BRANCH_ORDER do
	local branch = StromData.BRANCHES[branchId]
	for _, slot in SLOTS do
		local content = CONTENT[branchId][slot[1]]
		if content then
			add(`{branchId}_{slot[1]}`, branchId, content, slot[2], branch.angle + slot[3], slot[5], branch.color, LEVELS[slot[1]])
			link(if slot[4] == "start" then "start" else `{branchId}_{slot[4]}`, `{branchId}_{slot[1]}`)
		end
	end
end

-- Co hráč vlastní --------------------------------------------------------------------------------
-- V atributu "Strom" je pro každé čtyři uzly jeden znak 0-f. START vlastní každý.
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

-- Sečte uzly. Vlastnosti začínají na base.
function StromData.sum(owned: { [string]: boolean }): { [string]: number }
	local values = {}
	for id, stat in StromData.STATS do
		values[id] = stat.base
	end
	for id in owned do
		local node = StromData.BY_ID[id]
		if node then
			for stat, amount in node.effects do
				values[stat] += amount
			end
		end
	end
	return values
end

-- Koupit jde uzel, který sousedí s něčím, co hráč má.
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

-- Otevře se na tomhle levelu něco nového ve stromu?
function StromData.unlocksAt(level: number): boolean
	for _, needed in LEVELS do
		if needed == level and level > 1 then
			return true
		end
	end
	return false
end

-- Kolik bodů hráči zbývá. Nikde se neukládají, počítají se z levelu a z toho, co už za ně koupil.
-- free = uzly koupené dřív za peníze, ty body nestojí. extra = body vyhrané ve spinu.
function StromData.pointsLeft(owned: { [string]: boolean }, level: number, free: { [string]: boolean }, extra: number): number
	local left = (level - 1) * StromData.POINTS_PER_LEVEL + extra
	for id in owned do
		local node = StromData.BY_ID[id]
		if node and not free[id] then
			left -= node.price
		end
	end
	return math.max(0, left)
end

-- Nejlevnější otevřený uzel, který zlepší danou vlastnost.
function StromData.cheapest(owned: { [string]: boolean }, stat: string): Node?
	local best: Node? = nil
	for _, node in StromData.NODES do
		if node.effects[stat] and (not best or node.price < best.price) and StromData.isOpen(owned, node) then
			best = node
		end
	end
	return best
end

return StromData
