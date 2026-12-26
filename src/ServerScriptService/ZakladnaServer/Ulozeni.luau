-- Ukládání základny: DataStore "Zakladna_v1", klíč "Base_<UserId>". Zámek hlídá, aby stejná data nepsaly dva servery.
-- Co se nepovedlo načíst, to se nikdy nepřepíše (hráč pak hraje bez ukládání).
local HttpService = game:GetService("HttpService")

local Ulozeni = {}
Ulozeni.__index = Ulozeni
Ulozeni.VERSION = 1
Ulozeni.LOCK_TIME = 300 -- starší zámek patří serveru, který spadl
Ulozeni.TRIES = 8 -- kolikrát se čeká na cizí zámek, pak se převezme (starý server to při ukládání pozná a nic nepřepíše)
Ulozeni.WAIT = 4

-- Jen to, co DataStore umí uložit. Nekonečna, funkce a objekty zahodí, tabulka s dírami dostane textové klíče.
function Ulozeni.clean(value: any, depth: number?): any
	local level = depth or 0
	local kind = typeof(value)
	if kind == "number" then
		return if value == value and math.abs(value) < math.huge then value else nil
	elseif kind == "string" then
		return if utf8.len(value) then value else nil
	elseif kind == "boolean" then
		return value
	elseif kind ~= "table" or level > 12 then
		return nil
	end
	local count = 0
	for _ in value do
		count += 1
	end
	local copy = {}
	if count == #value then
		for _, item in value do
			table.insert(copy, Ulozeni.clean(item, level + 1))
		end
	else
		for key, item in value do
			if typeof(key) == "string" or typeof(key) == "number" then
				copy[tostring(key)] = Ulozeni.clean(item, level + 1)
			end
		end
	end
	return copy
end

-- store = nil vypne ukládání. options jsou pro zkoušky: wait, now, quick (netrpělivé načítání ve Studiu).
function Ulozeni.new(store: any, options: any?)
	local given = options or {}
	return setmetatable({
		store = store,
		wait = given.wait or task.wait,
		now = given.now or os.time,
		quick = given.quick or false,
	}, Ulozeni)
end

local function key(userId: number): string
	return "Base_" .. userId
end

-- Vrátí záznam { userId, token, data, canSave }. data = nil, když hráč nic uloženého nemá nebo se nenačetlo.
-- alive() = je hráč ještě ve hře? Když odešel během čekání, vrátí nil.
function Ulozeni:load(userId: number, alive: () -> boolean): any
	local record = { userId = userId, token = HttpService:GenerateGUID(false), data = nil, canSave = false, problem = nil :: string?, last = "", lastTime = self.now() }
	if not self.store then
		record.problem = "off"
		return record
	end
	local failed = 0
	for attempt = 1, self.TRIES do
		local state, found = "", nil
		local ok, problem = pcall(function()
			self.store:UpdateAsync(key(userId), function(old)
				state, found = "", nil
				if old ~= nil and (typeof(old) ~= "table" or (typeof(old.v) == "number" and old.v > self.VERSION)) then
					state = "broken"
					return nil
				end
				local lock = old and old.lock
				if typeof(lock) == "table" and typeof(lock.t) == "number" and self.now() - lock.t < self.LOCK_TIME and attempt < self.TRIES then
					state = "locked"
					return nil
				end
				local new = old or { v = self.VERSION }
				new.lock = { id = record.token, t = self.now() }
				state, found = "ok", new
				return new, { userId }
			end)
		end)
		if ok and state == "ok" then
			record.data, record.canSave = found, true
			if not alive() then
				self:save(record, found, true)
				return nil
			end
			return record
		elseif ok and state == "broken" then
			warn("[Zakladna] uložená data hráče", userId, "nejdou přečíst, nechávám je být")
			record.problem = "broken"
			return record
		elseif not ok then
			failed += 1
			warn("[Zakladna] načtení se nepovedlo:", problem)
			if failed >= (if self.quick then 1 else 4) then
				break
			end
		end
		if not alive() then
			return nil
		end
		self.wait(self.WAIT)
	end
	record.problem = "failed"
	return record
end

-- Uloží data. release = hráč odchází, zámek se pustí. Vrací true, když je uloženo.
function Ulozeni:save(record: any, data: any, release: boolean?): boolean
	-- dvě ukládání stejného hráče nesmí běžet přes sebe
	while record.saving do
		task.wait()
	end
	if not record.canSave then
		return false
	end
	local packed = Ulozeni.clean(data)
	packed.v, packed.lock = self.VERSION, nil
	local json = HttpService:JSONEncode(packed)
	if not release and json == record.last and self.now() - record.lastTime < self.LOCK_TIME / 2 then
		return true -- nic nového a zámek je ještě čerstvý
	end
	record.saving = true
	local saved, lost = false, false
	for attempt = 1, if release then 5 else 3 do
		local ok, problem = pcall(function()
			self.store:UpdateAsync(key(record.userId), function(old)
				lost = false
				if old ~= nil and (typeof(old) ~= "table" or typeof(old.lock) ~= "table" or old.lock.id ~= record.token) then
					lost = true
					return nil
				end
				packed.lock = if release then nil else { id = record.token, t = self.now() }
				return packed, { record.userId }
			end)
		end)
		if ok then
			saved = not lost
			break
		end
		warn("[Zakladna] uložení se nepovedlo:", problem)
		self.wait(attempt)
	end
	if saved then
		record.last, record.lastTime = json, self.now()
	end
	if lost then
		warn("[Zakladna] data hráče", record.userId, "si převzal jiný server, tady už se neukládají")
	end
	if lost or release then
		record.canSave = false
	end
	record.lost = lost
	record.saving = false
	return saved
end

return Ulozeni
