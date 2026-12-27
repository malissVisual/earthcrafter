-- GAME LANGUAGE = ENGLISH: every text a player can see must be in English. See ServerScriptService.README_FOR_CLAUDE.
-- Kolíky (první krok, přání majitele: malá práce ve dvou). Hráč kolík rukou zapíchne do obrysu, kolík pak volně trčí
-- ze země a je trochu nakřivo. Zatlouct ho musí někdo kladivem (kdokoli, i ten, kdo ho zapíchl): HITS ran, každá ho
-- zasune o kus níž a narovná. Krok kolíků skončí, až jsou všechny zapíchnuté i zatlučené (runPieces v KopaniServer).
-- Kliknutí jde přes Klikani (druh "zatlouct"), KopaniClient ukazuje "Hammer in" a dá do ruky kladivo, HudClient vede k volnému kolíku.
-- Volný kolík má atribut Volny = true a Rany = počet ran.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")
local TweenService = game:GetService("TweenService")

local Klikani = require(ServerScriptService:WaitForChild("Klikani"))
local KopaniApi = require(ServerScriptService:WaitForChild("KopaniApi"))
local Vylepseni = require(ReplicatedStorage:WaitForChild("Vylepseni"))

local Koliky = {}
Koliky.HITS = 4 -- kolik ran potřebuje jeden kolík
local RAISE = 2 -- o kolik volný kolík trčí výš než zatlučený (kolík je dlouhý asi 3.9)
local SINK = 1.6 -- zatlučený kolík sedí o tolik hlouběji než obrys, volný je tak jen kousek nad ním a špičkou v zemi
local TILT = math.rad(7) -- jak moc je volný kolík nakřivo
local HIT_SOUND = "rbxassetid://122966251252708"
local HIT_TWEEN = TweenInfo.new(0.12, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
local REACH_SLACK = 2

type Stake = { part: BasePart, final: CFrame, ground: Vector3, axis: Vector3, offsets: { [BasePart]: CFrame }, hits: number, sound: Sound, index: number }
local stakes: { [BasePart]: Stake } = {}
local expected, hitsDone, lastIndex = 0, 0, 0
local deps: { readyRoot: (Player) -> BasePart?, pay: (Player, number) -> () }? = nil

-- KopaniServer dá funkce, které má jen on (tempo úderů podle rychlosti práce, výplata).
function Koliky.init(given: { readyRoot: (Player) -> BasePart?, pay: (Player, number) -> () })
	deps = given
end

-- Začátek kroku kolíků: count = kolik kolíků se bude zatloukat.
function Koliky.reset(count: number)
	table.clear(stakes)
	expected, hitsDone = count, 0
end

-- Je ještě nějaký kolík volný?
function Koliky.waiting(): boolean
	return next(stakes) ~= nil
end

-- Kolik zatloukání je hotovo, 0 až 1.
function Koliky.done(): number
	return if expected > 0 then math.min(1, hitsDone / (expected * Koliky.HITS)) else 1
end

local function frameAt(stake: Stake, hits: number): CFrame
	local left = 1 - hits / Koliky.HITS
	local lean = CFrame.new(stake.ground) * CFrame.fromAxisAngle(stake.axis, TILT * left) * CFrame.new(-stake.ground)
	return lean * (stake.final + Vector3.new(0, RAISE * left, 0))
end

local function moveTo(stake: Stake, hits: number, smooth: boolean)
	local frame = frameAt(stake, hits)
	local goals = { [stake.part] = frame }
	for mesh, offset in stake.offsets do
		goals[mesh] = frame * offset
	end
	for part, goal in goals do
		if smooth then
			TweenService:Create(part, HIT_TWEEN, { CFrame = goal }):Play()
		else
			part.CFrame = goal
		end
	end
end

-- Þr kladivem. Server hlídá fázi, tempo, dosah a že je kolík ještě volný.
function Koliky.hit(player: Player, part: BasePart)
	local stake = stakes[part]
	local carry = player:GetAttribute("Carry")
	if not stake or not deps or workspace.Site:GetAttribute("Phase") ~= "Build" or (carry ~= nil and carry ~= "koliky") then
		return
	end
	local root = deps.readyRoot(player)
	if not root then
		return
	end
	local at = part.CFrame:PointToObjectSpace(root.Position)
	local half = part.Size / 2
	if (at - at:Max(-half):Min(half)).Magnitude > Vylepseni.value(player, "dosah") + REACH_SLACK then
		return
	end
	stake.hits += 1
	hitsDone += 1
	part:SetAttribute("Rany", stake.hits)
	stake.sound.PlaybackSpeed = 0.75 + stake.hits * 0.08
	stake.sound:Play()
	deps.pay(player, Vylepseni.WORK_MONEY * Vylepseni.value(player, "remeslo"))
	KopaniApi.Buffy.bench(player, 1000 + stake.index) -- počítá se jako úder na stole (rytmus práce, práce ve dvou)
	moveTo(stake, stake.hits, true)
	if stake.hits >= Koliky.HITS then
		stakes[part] = nil
		part:SetAttribute("Volny", nil)
		Klikani.remove(part)
	end
end

-- Kolík byl právě zapíchnutý (volá putPiece, ještě než díl přijde do Site.Marks). part = neviditelný kvádr s modelem.
function Koliky.placed(part: BasePart)
	local offsets = {}
	for _, mesh in part:GetChildren() do
		if mesh:IsA("BasePart") then
			offsets[mesh] = part.CFrame:ToObjectSpace(mesh.CFrame)
		end
	end
	local angle = math.random() * math.pi * 2
	lastIndex += 1
	local sound = Instance.new("Sound")
	sound.Name = "Uder"
	sound.SoundId = HIT_SOUND
	sound.Volume = 0.8
	sound.RollOffMaxDistance = 90
	sound.Parent = part
	local stake: Stake = {
		part = part,
		final = part.CFrame - Vector3.new(0, SINK, 0),
		ground = part.Position - Vector3.new(0, part.Size.Y / 2, 0),
		axis = Vector3.new(math.cos(angle), 0, math.sin(angle)),
		offsets = offsets,
		hits = 0,
		sound = sound,
		index = lastIndex,
	}
	stakes[part] = stake
	part:SetAttribute("Volny", true)
	part:SetAttribute("Rany", 0)
	moveTo(stake, 0, false)
	Klikani.add(part, "zatlouct", 24, function(player)
		Koliky.hit(player, part)
	end, CFrame.identity, part.Size + Vector3.new(0.8, 0.4, 0.8))
end

return Koliky
