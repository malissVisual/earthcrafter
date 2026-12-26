-- Oblečení dělníka z Blenderu na vlastním avataru hráče: hlava, obličej a barva kůže zůstanou jeho (přání majitele).
-- Vlasy a čepice se schovají pod přilbu, tělo zakryje oblečení.
-- Kusy jsou v ReplicatedStorage.Stavar.Kusy (zdroj: Documents/RobloxIkonky/stavar.py), jméno je <část těla>_<barva><typ A-D>.
-- Kus bez písmene mají všechny typy. Poloha kusu ve složce = jeho posun od středu části těla. Kusy se natáhnou mezi klouby
-- postavy, takže sedí na každou a hýbou se s jejími animacemi. takeOff() vrátí všechno, jak bylo. Kdy, rozhoduje StavarServer.
-- Modul i Kusy jsou v ReplicatedStorage, protože si je bere i klient (ReplicatedFirst.PrechodClient.Placnuti).
local pieces = script.Parent:WaitForChild("Kusy")
local Skiny = require(game:GetService("ReplicatedStorage"):WaitForChild("Skiny")) -- barvy a ozdoby koupených skinů

local Oblek = {}

-- true = hráč má vlastní hlavu a kůži, false = celá hlava stavaře z Blenderu (typy A-D, knír, plnovous, cop, brýle)
local OWN_HEAD = true
local HEAD_GEAR = { helma = true, tmava = true, kov = true, svetlo = true, cervena = true } -- přilba, čelovka a sluchátka
-- Doplňky na obličeji zůstanou, vlasy a čepice by lezly přes přilbu a ostatní přes vestu.
local KEEP = { [Enum.AccessoryType.Face] = true, [Enum.AccessoryType.Eyebrow] = true, [Enum.AccessoryType.Eyelash] = true }

local rgb = Color3.fromRGB
-- Každý hráč má jiného stavaře. type = tvar hlavy: A knír, B cop, C plnovous, D brýle a bradka.
-- Barva trika a kalhot je v Kusy, triko je stejné jako rukávy v pohledu z první osoby (SLEEVE v KopaniClient).
Oblek.STYLES = {
	{ type = "A", helma = rgb(255, 200, 40), vesta = rgb(255, 118, 32), pokozka = rgb(234, 184, 146), vlasy = rgb(96, 58, 34) },
	{ type = "C", helma = rgb(216, 58, 48), vesta = rgb(255, 150, 40), pokozka = rgb(240, 190, 156), vlasy = rgb(178, 84, 36) },
	{ type = "B", helma = rgb(245, 245, 240), vesta = rgb(196, 232, 50), pokozka = rgb(246, 205, 172), vlasy = rgb(222, 132, 58) },
	{ type = "D", helma = rgb(56, 128, 224), vesta = rgb(196, 232, 50), pokozka = rgb(128, 82, 56), vlasy = rgb(30, 24, 24) },
	{ type = "A", helma = rgb(80, 176, 80), vesta = rgb(255, 118, 32), pokozka = rgb(226, 170, 130), vlasy = rgb(176, 176, 178) },
	{ type = "C", helma = rgb(150, 90, 210), vesta = rgb(255, 200, 40), pokozka = rgb(198, 140, 98), vlasy = rgb(38, 30, 28) },
}

-- Jak je základní postava vymodelovaná: šířka a hloubka části, výška horního a dolního kloubu od jejího středu.
-- top / bottom = začátek jména RigAttachment v postavě (nil = okraj části), hold = který konec zůstane přesně na místě.
type Fit = { x: number, z: number, high: number, low: number, top: string?, bottom: string?, hold: string?, maxX: number?, side: boolean? }
local FIT: { [string]: Fit } = {
	UpperTorso = { x = 1.6, z = 1, high = 0.8, low = -0.8, top = "Neck", bottom = "Waist" },
	LowerTorso = { x = 1.6, z = 1, high = 0.25, low = -0.25, top = "Waist", bottom = "RightHip" },
	UpperArm = { x = 0.72, z = 0.635, high = 0.36, low = -0.36, top = "Shoulder", bottom = "Elbow", side = true },
	LowerArm = { x = 0.73, z = 0.635, high = 0.36, low = -0.43, top = "Elbow", bottom = "Wrist", side = true },
	Hand = { x = 0.55, z = 0.375, high = 0.26, low = -0.31, top = "Wrist", side = true },
	UpperLeg = { x = 0.78, z = 0.91, high = 0.46, low = -0.46, top = "Hip", bottom = "Knee", side = true },
	LowerLeg = { x = 0.72, z = 0.91, high = 0.32, low = -0.38, top = "Knee", bottom = "Ankle", side = true },
	Foot = { x = 0.74, z = 1.23, high = 0.15, low = -0.335, top = "Ankle", hold = "low", maxX = 1.15, side = true },
}
local MIN, MAX = 0.85, 1.35 -- o kolik se smí postava zúžit a rozšířit
local HELMET_UP = 0.17 -- o kolik je přilba výš na vlastní hlavě, jinak by kšilt zakryl oči
local HEAD = 1.2 -- velikost hlavy, na kterou je modelovaná

type Look = { skin: string?, hidden: { [Instance]: number }, added: RBXScriptConnection }
local looks: { [Model]: Look } = {}

local function attach(part: BasePart, body: BasePart, offset: CFrame, model: Model)
	part.Anchored, part.CanCollide, part.CanQuery, part.CanTouch, part.Massless = false, false, false, false, true
	part.CFrame = body.CFrame * offset
	local weld = Instance.new("Weld")
	weld.Part0, weld.Part1, weld.C0 = body, part, offset
	weld.Parent = part
	part.Parent = model
end

-- Poloha kloubu v části těla, nebo nil.
local function joint(body: BasePart, name: string?): Vector3?
	local found = name and body:FindFirstChild(name .. "RigAttachment")
	return if found and found:IsA("Attachment") then found.Position else nil
end

-- Kolikrát se kusy na téhle části těla natáhnou a o kolik posunou.
local function fitting(character: Model, body: BasePart, place: string, side: string): (Vector3, Vector3)
	if place == "Head" then
		local scale = math.clamp(body.Size.Y / HEAD, 0.7, 1.6)
		return Vector3.one * scale, Vector3.new(0, if OWN_HEAD then HELMET_UP * scale else 0, 0)
	end
	local fit = FIT[place]
	local top = joint(body, fit.top and (if fit.side then side .. fit.top else fit.top))
	local bottom = joint(body, fit.bottom and (if fit.side then side .. fit.bottom else fit.bottom))
	local high = if top then top.Y else body.Size.Y / 2 * math.min(1, fit.high * 2 / (fit.high - fit.low))
	local low = if bottom then bottom.Y else -body.Size.Y / 2
	local scaleY = math.clamp((high - low) / (fit.high - fit.low), 0.7, 1.6)
	local shiftY = if fit.hold == "low" then low - fit.low * scaleY else high - fit.high * scaleY
	-- opasek a kalhoty musí být stejně široké jako hrudník
	local measure, from = body, fit
	if place == "LowerTorso" then
		measure, from = character:FindFirstChild("UpperTorso") or body, FIT.UpperTorso
	end
	local scaleX = math.clamp(measure.Size.X / from.x, MIN, fit.maxX or MAX)
	local scaleZ = math.clamp(measure.Size.Z / from.z, MIN, MAX)
	-- některé postavy mají páteř jinde než uprostřed trupu
	local shiftZ = if not fit.side and top and bottom then (top.Z + bottom.Z) / 2 else 0
	return Vector3.new(scaleX, scaleY, scaleZ), Vector3.new(0, shiftY, shiftZ)
end

local function hidePart(look: Look, item: Instance)
	if (item:IsA("BasePart") or item:IsA("Decal")) and look.hidden[item] == nil then
		look.hidden[item] = item.Transparency
		item.Transparency = 1
	end
end

-- Schová doplněk nebo část těla i s obličejem. Nástroje a batoh zůstanou vidět.
local function hide(look: Look, item: Instance)
	if OWN_HEAD and (item.Name == "Head" or (item:IsA("Accessory") and KEEP[item.AccessoryType])) then
		return
	end
	if item:IsA("Accessory") or (item:IsA("BasePart") and item.Name ~= "HumanoidRootPart") then
		hidePart(look, item)
		for _, inside in item:GetDescendants() do
			hidePart(look, inside)
		end
	end
end

function Oblek.isWorn(character: Model): boolean
	return looks[character] ~= nil
end

-- Který koupený skin má postava na sobě (nil = obyčejný stavař).
function Oblek.skinOf(character: Model): string?
	local look = looks[character]
	return if look then look.skin else nil
end

-- skin = styl z ReplicatedStorage.Skiny, nil = obyčejný stavař s číslem index.
function Oblek.wear(character: Model, index: number, skin: string?)
	if looks[character] or not character:FindFirstChild("Head") or not character:FindFirstChild("UpperTorso") then
		return
	end
	local style: { [string]: any } = Oblek.STYLES[(index - 1) % #Oblek.STYLES + 1]
	local paints = if skin and Skiny.STYLES[skin] then Skiny.STYLES[skin].body else {}
	local look: Look = { skin = skin, hidden = {} } :: any
	looks[character] = look
	for _, item in character:GetChildren() do
		hide(look, item)
	end
	look.added = character.ChildAdded:Connect(function(item) -- vzhled z Robloxu může dorazit později
		task.defer(function()
			if looks[character] == look and item.Parent == character then
				hide(look, item)
			end
		end)
	end)

	local arm = character:FindFirstChild("RightLowerArm") or character:FindFirstChild("Head")
	local bodyColor = if OWN_HEAD and arm then (arm :: BasePart).Color else style.pokozka
	local model = Instance.new("Model")
	model.Name = "Stavar"
	local measured: { [BasePart]: { Vector3 } } = {}
	for _, piece in pieces:GetChildren() do
		local where, color, letter = piece.Name:match("^(%a+)_(%l+%d*)(%u?)$")
		local wanted = letter == "" or letter == style.type
		if OWN_HEAD and where == "Head" then
			wanted = letter == "" and HEAD_GEAR[color] == true
		end
		if wanted then
			local onlySide, place = where:match("^(Right)(%a+)")
			if not onlySide then
				onlySide, place = where:match("^(Left)(%a+)")
			end
			place = place or where
			local sides = if onlySide then { onlySide } elseif FIT[place] and FIT[place].side then { "Left", "Right" } else { "" }
			for _, side in sides do
				local body = character:FindFirstChild(side .. place) :: BasePart?
				if body then
					local fit = measured[body]
					if not fit then
						fit = { fitting(character, body, place, side) }
						measured[body] = fit
					end
					local copy = piece:Clone()
					copy.Size = piece.Size * fit[1]
					local paint = paints[color]
					copy.Color = if color == "pokozka" then bodyColor elseif paint then paint[1] else style[color] or piece.Color
					if paint then
						copy.Material = paint[2]
					end
					attach(copy, body, CFrame.new(piece.Position * fit[1] + fit[2]) * piece.CFrame.Rotation, model)
				end
			end
		end
	end
	local head = character:FindFirstChild("Head") :: BasePart
	if skin then -- ozdoby na přilbě
		local scale, shift = fitting(character, head, "Head", "")
		for _, copy in Skiny.ornaments("pracovnik", skin) do
			local at = copy.CFrame
			copy.Size *= scale
			attach(copy, head, CFrame.new(at.Position * scale + shift) * at.Rotation, model)
		end
	end
	model.Parent = character
end

function Oblek.takeOff(character: Model)
	local look = looks[character]
	if not look then
		return
	end
	looks[character] = nil
	look.added:Disconnect()
	local model = character:FindFirstChild("Stavar")
	if model then
		model:Destroy()
	end
	for item, transparency in look.hidden do
		(item :: any).Transparency = transparency
	end
end

-- Postava zmizela, není co vracet.
function Oblek.forget(character: Model)
	local look = looks[character]
	if look then
		looks[character] = nil
		look.added:Disconnect()
	end
end

return Oblek
