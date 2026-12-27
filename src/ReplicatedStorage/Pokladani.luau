-- GAME LANGUAGE = ENGLISH: every text a player can see must be in English. See ServerScriptService.README_FOR_CLAUDE.
-- Plynulé pokládání (přání majitele 2026-12-27). Jen na klientu, o všem dál rozhoduje server (KopaniServer putPiece).
-- KopaniClient po kliku zavolá predict: obrys hned zmizí, z hromádky v rukou vyletí místní kopie dílku a dosedne na místo,
-- hromádka v rukou se hned zmenší (shown). BatohClient zavolá arrived, když ze serveru přijde opravdový dílek
-- (Site.Building / Marks s atributem Druh): ten zůstane schovaný, dokud kopie nedosedne, pak se vymění bez cuknutí.
-- Když server dílek nevezme (nepřijde do WAIT + ping), kopie zmizí a obrys se vrátí (onRefused).
-- Vzhled kopie: KopaniServer (Pristi.shape, runPieces) píše na obrys atributy Vzhled (barva), VzhledMat, VzhledPruhl.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Stavby = require(ReplicatedStorage:WaitForChild("Stavby"))

local Pokladani = {
	FLY = 0.22, -- let z rukou na místo
	SETTLE = 0.12, -- dosednutí (malý propad a zakývání)
	WAIT = 0.6, -- jak dlouho se čeká na server (k tomu ping)
	FADE = 0.18,
	-- Kolík zapíchne ruka (BatohClient), pochodeň zapaluje OhenClient, žebřík je jinde: ty se nekopírují, jen se zmenší hromádka.
	NO_COPY = { koliky = true, pochoden = true, zebrik = true },
	tap = nil :: ((material: string, at: Vector3) -> ())?, -- zvuk dosednutí, dodá BatohClient
	special = {} :: { [string]: (part: BasePart) -> number }, -- hlína a drny se roztírají na místě (BatohClient), vrátí délku
	handTop = nil :: BasePart?, -- horní kousek hromádky v rukou (KopaniClient addPile), odtud dílek vyletí
	queued = nil :: BasePart?, -- obrys, přes který zaměřovač přejel během pauzy při držení (KopaniClient), nejvýš jeden
}

type Piece = { part: BasePart, offset: CFrame, size: Vector3, transparency: number }
type Entry = {
	ghost: BasePart,
	material: string,
	goal: CFrame,
	born: number,
	wait: number,
	keep: number,
	copy: Model?,
	pieces: { Piece },
	start: CFrame,
	startScale: number,
	control: Vector3,
	special: boolean,
	landed: boolean,
	counted: boolean,
	real: Instance?,
	hidden: { BasePart },
	refused: number?,
	onRefused: (() -> ())?,
}

local player = Players.LocalPlayer
local pending: { Entry } = {}
local folder: Folder? = nil

local function getFolder(): Folder
	if not folder or not folder.Parent then
		local fresh = Instance.new("Folder")
		fresh.Name = "PokladaniKopie"
		fresh.Parent = workspace
		folder = fresh
	end
	return folder :: Folder
end

local function materialOf(name: any, fallback: Enum.Material): Enum.Material
	if typeof(name) == "string" then
		local ok, value = pcall(function()
			return (Enum.Material :: any)[name]
		end)
		if ok and value then
			return value
		end
	end
	return fallback
end

-- Kopie dílku podle obrysu: stejný tvar (díly obrysu), barva a materiál z atributů Vzhled.
local function copyOf(ghost: BasePart, material: string): (Model, { Piece })
	local def = Stavby.MATERIALS[material]
	local model = Instance.new("Model")
	model.Name = "Kopie"
	local shapes = {}
	for _, child in ghost:GetChildren() do
		if child:IsA("BasePart") then
			table.insert(shapes, child)
		end
	end
	local list: { Piece } = {}
	for _, source in if #shapes > 0 then shapes else { ghost } do
		local part = source:Clone()
		part:ClearAllChildren()
		part.Anchored = true
		part.CanCollide, part.CanTouch, part.CanQuery, part.CastShadow = false, false, false, true
		local color = source:GetAttribute("Vzhled")
		part.Color = if typeof(color) == "Color3" then color elseif def then def.color else part.Color
		part.Material = materialOf(source:GetAttribute("VzhledMat"), if def then def.material else Enum.Material.Wood)
		part.Transparency = source:GetAttribute("VzhledPruhl") or 0
		part.LocalTransparencyModifier = 0
		for name in part:GetAttributes() do
			part:SetAttribute(name, nil)
		end
		part.Parent = model
		table.insert(list, { part = part, offset = ghost.CFrame:ToObjectSpace(source.CFrame), size = source.Size, transparency = part.Transparency })
	end
	return model, list
end

local function pose(entry: Entry, frame: CFrame, scale: number)
	for _, piece in entry.pieces do
		piece.part.Size = piece.size * scale
		piece.part.CFrame = frame * (piece.offset.Rotation + piece.offset.Position * scale)
	end
end

local function showReal(entry: Entry)
	for _, part in entry.hidden do
		part.LocalTransparencyModifier = 0
	end
	table.clear(entry.hidden)
end

-- Klik: dílek letí hned, server se dozví zároveň. from = odkud letí (nil = zpod kamery).
function Pokladani.predict(ghost: BasePart, material: string, onRefused: (() -> ())?)
	local ping = player:GetNetworkPing()
	local entry: Entry = {
		ghost = ghost,
		material = material,
		goal = ghost.CFrame,
		born = os.clock(),
		wait = Pokladani.WAIT + math.min(ping * 2, 1.2),
		keep = Pokladani.FLY + Pokladani.SETTLE,
		pieces = {},
		start = ghost.CFrame,
		startScale = 1,
		control = ghost.Position,
		special = false,
		landed = false,
		counted = false,
		hidden = {},
		onRefused = onRefused,
	}
	if not Pokladani.NO_COPY[material] then
		local model, pieces = copyOf(ghost, material)
		entry.copy, entry.pieces = model, pieces
		local special = Pokladani.special[material]
		if special and #pieces == 1 then
			-- Hlína a drny se roztírají rovnou na místě, nelétají.
			pose(entry, entry.goal, 1)
			model.Parent = getFolder()
			entry.special, entry.landed = true, true
			entry.keep = special(pieces[1].part)
		else
			local top = Pokladani.handTop
			if top and top:IsDescendantOf(workspace) then
				entry.start = top.CFrame
				entry.startScale = math.clamp(top.Size.Magnitude / math.max(ghost.Size.Magnitude, 0.01), 0.08, 1)
			else
				local camera = workspace.CurrentCamera
				entry.start = camera.CFrame * CFrame.new(0, -1.3, -2.2) * ghost.CFrame.Rotation
				entry.startScale = 0.35
			end
			local from, to = entry.start.Position, entry.goal.Position
			local lift = math.clamp((from - to).Magnitude * 0.2, 0.5, 2.2)
			entry.control = (from + to) / 2 + Vector3.new(0, lift + math.max(0, to.Y - from.Y) * 0.3, 0)
			pose(entry, entry.start, entry.startScale)
			model.Parent = getFolder()
		end
	end
	table.insert(pending, entry)
end

-- Přišel opravdový dílek. true = byl předpovězený a kopie se o něj postará (BatohClient už nic nepřehrává).
function Pokladani.arrived(part: BasePart): boolean
	local material = part:GetAttribute("Druh")
	local best: Entry?, bestFar = nil, 0.35
	for _, entry in pending do
		if entry.material == material and not entry.real and not entry.refused then
			local far = (entry.goal.Position - part.Position).Magnitude
			if far < bestFar then
				best, bestFar = entry, far
			end
		end
	end
	if not best then
		return false
	end
	best.real = part
	if not best.copy then
		return false -- kolík, pochodeň: animaci dělá jejich skript
	end
	for _, child in part:GetDescendants() do
		if child:IsA("BasePart") then
			child.LocalTransparencyModifier = 1
			table.insert(best.hidden, child)
		end
	end
	part.LocalTransparencyModifier = 1
	table.insert(best.hidden, part)
	return true
end

-- Kolik kusů ukázat v rukou: co ještě nese podle serveru minus to, co už letí a server ještě neodečetl.
function Pokladani.shown(count: number): number
	for _, entry in pending do
		if not entry.counted and not entry.refused then
			count -= 1
		end
	end
	return math.max(0, count)
end

-- Kolik kopií je teď ve vzduchu nebo čeká (pro testy).
function Pokladani.count(): number
	return #pending
end

-- Server ubral kusy z ruky: tolik nejstarších předpovědí je potvrzených.
local lastCount, lastCarry = player:GetAttribute("CarryCount") or 0, player:GetAttribute("Carry")
local function onCarry()
	local count, carry = player:GetAttribute("CarryCount") or 0, player:GetAttribute("Carry")
	if carry ~= lastCarry or not carry then
		for _, entry in pending do
			entry.counted = true
		end
	elseif count < lastCount then
		local drop = lastCount - count
		for _, entry in pending do
			if drop <= 0 then
				break
			end
			if not entry.counted and not entry.refused then
				entry.counted = true
				drop -= 1
			end
		end
	end
	lastCount, lastCarry = count, carry
end
player:GetAttributeChangedSignal("CarryCount"):Connect(onCarry)
player:GetAttributeChangedSignal("Carry"):Connect(onCarry)

local function easeOut(t: number): number
	return 1 - (1 - t) ^ 3
end

RunService.PreRender:Connect(function()
	local now = os.clock()
	for index = #pending, 1, -1 do
		local entry = pending[index]
		local age = now - entry.born
		local copy = entry.copy
		if copy and not entry.refused and not entry.special then
			if age < Pokladani.FLY then
				local e = easeOut(age / Pokladani.FLY)
				local from, to = entry.start.Position, entry.goal.Position
				local position = from:Lerp(entry.control, e):Lerp(entry.control:Lerp(to, e), e)
				local turn = entry.start.Rotation:Lerp(entry.goal.Rotation, e)
				pose(entry, CFrame.new(position) * turn, entry.startScale + (1 - entry.startScale) * e)
			elseif age < Pokladani.FLY + Pokladani.SETTLE then
				if not entry.landed then
					entry.landed = true
					if Pokladani.tap then
						task.spawn(Pokladani.tap, entry.material, entry.goal.Position)
					end
				end
				-- Dosedne: kousek se propadne, vrátí a lehce zakývá.
				local v = (age - Pokladani.FLY) / Pokladani.SETTLE
				local dip = math.sin(v * math.pi) * 0.06
				local wobble = math.sin(v * math.pi * 2) * (1 - v) * math.rad(1.6)
				pose(entry, entry.goal * CFrame.new(0, -dip, 0) * CFrame.Angles(wobble, 0, wobble * 0.5), 1)
			elseif not entry.landed or age - (Pokladani.FLY + Pokladani.SETTLE) < 0.05 then
				entry.landed = true
				pose(entry, entry.goal, 1)
			end
		end
		-- Opravdový dílek je tu a kopie dosedla: výměna ve stejném snímku.
		if copy and entry.real and age >= entry.keep and not entry.refused then
			showReal(entry)
			copy:Destroy()
			entry.copy, copy = nil, nil
		end
		if entry.real and not entry.real.Parent then
			showReal(entry)
		end
		-- Server dílek nevzal: kopie zmizí, obrys se vrátí.
		if not entry.real and not entry.refused and age > entry.wait then
			entry.refused = now
			if entry.onRefused then
				task.spawn(entry.onRefused)
			end
		end
		if entry.refused and copy then
			local f = (now - entry.refused) / Pokladani.FADE
			if f >= 1 then
				copy:Destroy()
				entry.copy, copy = nil, nil
			else
				pose(entry, entry.goal + Vector3.new(0, 0.5 * f, 0), 1 - 0.3 * f)
				for _, piece in entry.pieces do
					piece.part.Transparency = piece.transparency + (1 - piece.transparency) * f
				end
			end
		end
		-- Dílek, který položil někdo jiný (server nám kus z ruky neubral), se po čekání zase počítá do hromádky.
		if not copy and (entry.counted or entry.refused or age > entry.wait + (if entry.real then 0 else 2)) then
			showReal(entry)
			table.remove(pending, index)
		end
	end
end)

return Pokladani
