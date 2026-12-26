-- GAME LANGUAGE = ENGLISH: every text a player can see must be in English. See ServerScriptService.README_FOR_CLAUDE.
-- Sbírání surovin na ostrově. Všechno rozhoduje server, klient jen hlásí „máchl jsem do tohohle zdroje“.
-- env dodává okolí (čas, náhodu, sklad, posílání), aby se dalo zkoušet i bez spuštěné hry.
local Sber = {}
Sber.__index = Sber

local TOLERANCE = 4 -- server vidí hráče o kousek jinde než on sám
local BURST = 2

function Sber.new(env: any)
	local self = setmetatable({}, Sber)
	self.env = env
	self.rules = env.rules
	self.resources = env.resources
	self.home = {} -- [zdroj] = čím je, když zrovna není vzácný
	self.fallen = {} -- [zdroj] = kdy doroste
	self.hits = {} -- [hráč] = { [zdroj] = počet úderů }
	self.budget = {} -- [hráč] = { left, at }
	self.rest = {} -- [hráč] = { [surovina] = zbytek po násobení }
	self.warned = {} -- [hráč] = kdy naposled dostal hlášku
	return self
end

function Sber:addNode(node: Instance)
	local id = node:GetAttribute("Surovina")
	if self.home[node] or not id or not self.rules.GATHER[id] then
		return
	end
	self.home[node] = if id == "iron" then "stone" else id
	node:SetAttribute("Zbyva", self.rules.GATHER[id].harvests)
end

function Sber:removeNode(node: Instance)
	self.home[node], self.fallen[node] = nil, nil
end

function Sber:forget(player: Instance)
	self.hits[player], self.budget[player], self.rest[player], self.warned[player] = nil, nil, nil, nil
end

function Sber:warn(player: Instance, text: string)
	local now = self.env.now()
	if now - (self.warned[player] or -10) > 2 then
		self.warned[player] = now
		self.env.send(player, "error", text)
	end
end

-- Klikač dostane stejně jako ten, kdo drží tlačítko.
function Sber:mayHit(player: Instance): boolean
	local now = self.env.now()
	local budget = self.budget[player] or { left = BURST, at = now }
	self.budget[player] = budget
	budget.left = math.min(BURST, budget.left + (now - budget.at) / (self.rules.HIT_INTERVAL * 0.9))
	budget.at = now
	if budget.left < 1 then
		return false
	end
	budget.left -= 1
	return true
end

local function distanceTo(part: BasePart, point: Vector3): number
	local at = part.CFrame:PointToObjectSpace(point)
	local half = part.Size / 2
	return (at - Vector3.new(math.clamp(at.X, -half.X, half.X), math.clamp(at.Y, -half.Y, half.Y), math.clamp(at.Z, -half.Z, half.Z))).Magnitude
end

-- Vrátí, kolik kusů hráč dostal (0 = jen úder, nil = neplatné).
function Sber:hit(player: Instance, node: any): number?
	if typeof(node) ~= "Instance" or not self.home[node] or (node:GetAttribute("Zbyva") or 0) <= 0 then
		return nil
	end
	local zone = node:FindFirstChild("Zona")
	local position = self.env.position(player)
	if not zone or not position or not player:GetAttribute("NaZakladne") then
		return nil
	elseif distanceTo(zone, position) > self.rules.REACH + TOLERANCE or not self:mayHit(player) then
		return nil
	end
	local id = node:GetAttribute("Surovina")
	local def, resource = self.rules.GATHER[id], self.resources.LIST[id]
	if id == "iron" and (player:GetAttribute("Uroven_zakladny") or 1) < self.rules.IRON_TIER then
		self:warn(player, "This shiny rock is too hard. Reach the EXPERT tier first")
		return nil
	elseif self.env.most.get(player, id) >= self.env.most.limit(player) then
		self:warn(player, `Your store is full of {resource.name}! Use it or build more storage`)
		return nil
	end

	local hits = self.hits[player]
	if not hits or not hits[node] then
		hits = { [node] = 0 } -- rozdělaný je vždycky jen jeden zdroj
		self.hits[player] = hits
	end
	hits[node] += 1
	self.env.seen(player, node)
	if hits[node] < def.hits then
		return 0
	end
	self.hits[player] = nil
	return self:harvest(player, node, id, def)
end

function Sber:harvest(player: Instance, node: Instance, id: string, def: any): number
	local now = self.env.now()
	local rest = self.rest[player] or {}
	self.rest[player] = rest
	local rolled = self.env.random(def.amount[1], def.amount[2])
	if (node:GetAttribute("Bohaty") or 0) > now then
		rolled *= self.rules.RICH_BONUS
	end
	local exact = rolled * self.rules.boosts(player, now).gather + (rest[id] or 0)
	local amount = math.floor(exact + 1e-6)
	rest[id] = math.max(0, exact - amount)
	local added = self.env.most.add(player, id, amount)

	local left = node:GetAttribute("Zbyva") - 1
	if left <= 0 then
		local grows = now + self.env.random(def.regrow[1], def.regrow[2])
		self.fallen[node] = grows
		node:SetAttribute("Roste_do", grows)
		node:SetAttribute("Bohaty", nil)
	end
	node:SetAttribute("Zbyva", math.max(0, left))
	self.env.all("gather", node, player, id, added)
	return added
end

-- Jednou za vteřinu: co mělo dorůst, doroste.
function Sber:tick()
	local now = self.env.now()
	for node, at in self.fallen do
		if now >= at then
			self.fallen[node] = nil
			local id = self.home[node]
			if id == "stone" and self.env.ironOpen() and self.env.chance() < self.rules.IRON_CHANCE then
				id = "iron"
			end
			node:SetAttribute("Surovina", id)
			node:SetAttribute("Roste_do", nil)
			node:SetAttribute("Zbyva", self.rules.GATHER[id].harvests)
		end
	end
end

-- Rozhledna: označí pár zdrojů jako bohaté a najde železo. Vrátí jejich seznam.
function Sber:discover(count: number, seconds: number): { Instance }
	local grown, stones, found = {}, {}, {}
	for node, home in self.home do
		if (node:GetAttribute("Zbyva") or 0) > 0 then
			if node:GetAttribute("Surovina") == "iron" then
				table.insert(found, node)
			else
				table.insert(grown, node)
				if home == "stone" then
					table.insert(stones, node)
				end
			end
		end
	end
	if #found == 0 and #stones > 0 and self.env.ironOpen() then
		local node = stones[self.env.random(1, #stones)]
		node:SetAttribute("Surovina", "iron")
		node:SetAttribute("Zbyva", self.rules.GATHER.iron.harvests)
		table.insert(found, node)
		table.remove(grown, table.find(grown, node))
	end
	local now = self.env.now()
	for _ = 1, math.min(count, #grown) do
		local node = table.remove(grown, self.env.random(1, #grown))
		node:SetAttribute("Bohaty", now + seconds)
		table.insert(found, node)
	end
	return found
end

-- Pletení lana z listí. Vrátí počet lan.
function Sber:craftRope(player: Instance): number
	local rope, most = self.rules.ROPE, self.env.most
	local space = most.limit(player) - most.get(player, "rope")
	local count = math.min(rope.atOnce, math.floor(most.get(player, "leaves") / rope.need.leaves), math.floor(space / rope.makes))
	if space < rope.makes then
		self:warn(player, "Your store is full of Rope!")
		return 0
	elseif count < 1 then
		self:warn(player, `You need {rope.need.leaves} Leaves to make a Rope`)
		return 0
	elseif not most.take(player, { leaves = count * rope.need.leaves }) then
		return 0
	end
	most.add(player, "rope", count * rope.makes)
	self.env.send(player, "use", "rope", { amount = count * rope.makes })
	return count
end

return Sber
