-- GAME LANGUAGE = ENGLISH: every text a player can see must be in English. See ServerScriptService.README_FOR_CLAUDE.
-- Skiny za Robuxy: lopata, krumpáč a pracovník v šesti stylech. Mění jen vzhled, ne rychlost kopání.
-- Barvy vyrábí Documents/RobloxIkonky/skiny.py (export), ozdoby z Blenderu patří do složky Ozdoby jako <druh>_<styl>_zdob a _zdob2.
-- Vlastnictví a nasazení řídí SkinyServer. Atributy hráče: SkinMa_<druh>_<styl> = true, Skin_<druh> = styl.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Skiny = {}

Skiny.KINDS = { "lopata", "krumpac", "pracovnik" }
-- price = cena v Robuxech, kterou určil majitel. Skutečnou cenu má herní propustka, tahle se ukazuje, než se načte.
Skiny.KIND = {
	lopata = { tab = "SHOVELS", name = "Shovel", price = 49 },
	krumpac = { tab = "PICKAXES", name = "Pickaxe", price = 49 },
	pracovnik = { tab = "WORKERS", name = "Worker", price = 149 },
}
-- Čísla herních propustek (game pass): <druh>_<styl> = číslo. Prodej se zapíná na webu Robloxu, do té doby shop ukazuje COMING SOON.
Skiny.PASSES = {
	lopata_candy = 2134190380,
	lopata_frost = 2133679231,
	lopata_lava = 2134092484,
	lopata_cyber = 2134184393,
	lopata_royal = 2133649114,
	lopata_galaxy = 2134176687,
	krumpac_candy = 2133657231,
	krumpac_frost = 2133597175,
	krumpac_lava = 2133368054,
	krumpac_cyber = 2134002817,
	krumpac_royal = 2133848894,
	krumpac_galaxy = 2134100641,
	pracovnik_candy = 2133687203,
	pracovnik_frost = 2133968763,
	pracovnik_lava = 2133548091,
	pracovnik_cyber = 2134184394,
	pracovnik_royal = 2133944715,
	pracovnik_galaxy = 2133780822,
} :: { [string]: number }

local rgb = Color3.fromRGB
local PLAST, KOV, NEON, SKLO, DREVO = Enum.Material.SmoothPlastic, Enum.Material.Metal, Enum.Material.Neon, Enum.Material.Glass, Enum.Material.Wood
Skiny.ORDER = { "candy", "frost", "lava", "cyber", "royal", "galaxy" }
-- Ukázka toho, co teprve přijde: v shopu mají COMING SOON a nejdou koupit. Až se dodělají, přesunou se do ORDER a dostanou propustky.
Skiny.SOON = { "toxic", "sakura", "phantom" }
Skiny.STYLES = {
	candy = {
		name = "Candy",
		tool = {
			kov = { rgb(255, 132, 178), PLAST },
			drevo = { rgb(250, 246, 240), PLAST },
			akcent = { rgb(226, 44, 62), PLAST },
			zdob = { rgb(226, 44, 62), PLAST },
			zdob2 = { rgb(250, 246, 240), PLAST },
		},
		body = {
			helma = { rgb(255, 132, 178), PLAST },
			vesta = { rgb(226, 44, 62), PLAST },
			triko = { rgb(255, 226, 236), PLAST },
			kosile = { rgb(255, 170, 200), PLAST },
			kalhoty = { rgb(246, 240, 236), PLAST },
			kalhoty2 = { rgb(226, 44, 62), PLAST },
			kuze = { rgb(226, 44, 62), PLAST },
			kuze2 = { rgb(168, 24, 46), PLAST },
			reflex = { rgb(250, 246, 240), PLAST },
			tmava = { rgb(150, 34, 60), PLAST },
			rukavice = { rgb(250, 246, 240), PLAST },
			rukavice2 = { rgb(226, 44, 62), PLAST },
			zdob = { rgb(250, 246, 240), PLAST },
			zdob2 = { rgb(226, 44, 62), PLAST },
			cervena = { rgb(226, 44, 62), PLAST },
		},
	},
	frost = {
		name = "Frost",
		tool = {
			kov = { rgb(128, 214, 250), SKLO },
			drevo = { rgb(226, 240, 250), PLAST },
			akcent = { rgb(44, 118, 208), PLAST },
			zdob = { rgb(196, 240, 255), SKLO },
			zdob2 = { rgb(110, 220, 255), NEON },
		},
		body = {
			helma = { rgb(150, 220, 250), PLAST },
			vesta = { rgb(44, 118, 208), PLAST },
			triko = { rgb(226, 240, 250), PLAST },
			kosile = { rgb(170, 210, 240), PLAST },
			kalhoty = { rgb(54, 84, 140), PLAST },
			kalhoty2 = { rgb(36, 60, 108), PLAST },
			kuze = { rgb(214, 232, 244), PLAST },
			kuze2 = { rgb(120, 170, 214), PLAST },
			reflex = { rgb(130, 230, 255), NEON },
			tmava = { rgb(30, 54, 100), PLAST },
			rukavice = { rgb(236, 246, 252), PLAST },
			rukavice2 = { rgb(44, 118, 208), PLAST },
			zdob = { rgb(190, 238, 255), SKLO },
			zdob2 = { rgb(130, 230, 255), NEON },
			cervena = { rgb(44, 118, 208), PLAST },
		},
	},
	lava = {
		name = "Lava",
		tool = {
			kov = { rgb(52, 42, 44), PLAST },
			drevo = { rgb(78, 48, 42), DREVO },
			akcent = { rgb(255, 96, 20), NEON },
			zdob = { rgb(255, 96, 16), NEON },
			zdob2 = { rgb(255, 186, 40), NEON },
		},
		body = {
			helma = { rgb(56, 44, 46), PLAST },
			vesta = { rgb(214, 48, 26), PLAST },
			triko = { rgb(58, 46, 48), PLAST },
			kosile = { rgb(255, 120, 30), PLAST },
			kalhoty = { rgb(46, 38, 42), PLAST },
			kalhoty2 = { rgb(30, 24, 28), PLAST },
			kuze = { rgb(84, 48, 40), PLAST },
			kuze2 = { rgb(44, 30, 30), PLAST },
			reflex = { rgb(255, 128, 24), NEON },
			tmava = { rgb(26, 22, 24), PLAST },
			rukavice = { rgb(214, 48, 26), PLAST },
			rukavice2 = { rgb(255, 128, 24), NEON },
			zdob = { rgb(255, 96, 16), NEON },
			zdob2 = { rgb(255, 186, 40), NEON },
			cervena = { rgb(214, 48, 26), PLAST },
		},
	},
	cyber = {
		name = "Cyber",
		tool = {
			kov = { rgb(54, 62, 82), KOV },
			drevo = { rgb(28, 30, 42), PLAST },
			akcent = { rgb(255, 40, 170), NEON },
			zdob = { rgb(0, 240, 255), NEON },
			zdob2 = { rgb(255, 40, 170), NEON },
		},
		body = {
			helma = { rgb(32, 36, 50), PLAST },
			vesta = { rgb(44, 50, 70), PLAST },
			triko = { rgb(24, 26, 38), PLAST },
			kosile = { rgb(255, 40, 170), PLAST },
			kalhoty = { rgb(26, 28, 40), PLAST },
			kalhoty2 = { rgb(50, 56, 78), PLAST },
			kuze = { rgb(58, 64, 88), PLAST },
			kuze2 = { rgb(24, 26, 38), PLAST },
			reflex = { rgb(0, 240, 255), NEON },
			tmava = { rgb(14, 16, 24), PLAST },
			rukavice = { rgb(44, 50, 70), PLAST },
			rukavice2 = { rgb(255, 40, 170), NEON },
			cervena = { rgb(255, 40, 170), NEON },
			zdob = { rgb(0, 240, 255), NEON },
			zdob2 = { rgb(255, 40, 170), NEON },
		},
	},
	royal = {
		name = "Royal",
		tool = {
			kov = { rgb(255, 200, 52), KOV },
			drevo = { rgb(92, 40, 150), PLAST },
			akcent = { rgb(255, 200, 52), KOV },
			zdob = { rgb(226, 30, 70), SKLO },
			zdob2 = { rgb(255, 226, 120), KOV },
		},
		body = {
			helma = { rgb(108, 46, 176), PLAST },
			vesta = { rgb(132, 58, 206), PLAST },
			triko = { rgb(250, 244, 232), PLAST },
			kosile = { rgb(255, 200, 52), KOV },
			kalhoty = { rgb(70, 32, 120), PLAST },
			kalhoty2 = { rgb(255, 200, 52), KOV },
			kuze = { rgb(112, 50, 40), PLAST },
			kuze2 = { rgb(255, 200, 52), KOV },
			reflex = { rgb(255, 206, 70), KOV },
			tmava = { rgb(54, 26, 88), PLAST },
			rukavice = { rgb(250, 244, 232), PLAST },
			rukavice2 = { rgb(255, 200, 52), KOV },
			zdob = { rgb(255, 200, 52), KOV },
			zdob2 = { rgb(226, 30, 70), SKLO },
			cervena = { rgb(132, 58, 206), PLAST },
		},
	},
	galaxy = {
		name = "Galaxy",
		tool = {
			kov = { rgb(62, 40, 150), PLAST },
			drevo = { rgb(30, 24, 66), PLAST },
			akcent = { rgb(240, 90, 210), NEON },
			zdob = { rgb(255, 236, 130), NEON },
			zdob2 = { rgb(120, 200, 255), NEON },
		},
		body = {
			helma = { rgb(62, 40, 150), PLAST },
			vesta = { rgb(44, 32, 104), PLAST },
			triko = { rgb(92, 62, 190), PLAST },
			kosile = { rgb(240, 90, 210), PLAST },
			kalhoty = { rgb(26, 22, 58), PLAST },
			kalhoty2 = { rgb(92, 62, 190), PLAST },
			kuze = { rgb(52, 38, 110), PLAST },
			kuze2 = { rgb(240, 90, 210), PLAST },
			reflex = { rgb(196, 150, 255), NEON },
			tmava = { rgb(22, 18, 46), PLAST },
			rukavice = { rgb(120, 84, 220), PLAST },
			rukavice2 = { rgb(255, 236, 130), NEON },
			zdob = { rgb(255, 236, 130), NEON },
			zdob2 = { rgb(240, 90, 210), NEON },
			cervena = { rgb(44, 32, 104), PLAST },
		},
	},
	toxic = {
		name = "Toxic",
		tool = {
			kov = { rgb(96, 220, 60), NEON },
			drevo = { rgb(52, 44, 60), PLAST },
			akcent = { rgb(150, 70, 200), PLAST },
			zdob = { rgb(190, 255, 90), NEON },
			zdob2 = { rgb(150, 70, 200), PLAST },
		},
		body = {
			helma = { rgb(96, 200, 60), PLAST },
			vesta = { rgb(70, 50, 92), PLAST },
			triko = { rgb(48, 44, 56), PLAST },
			kosile = { rgb(140, 230, 80), PLAST },
			kalhoty = { rgb(44, 40, 52), PLAST },
			kalhoty2 = { rgb(96, 200, 60), PLAST },
			kuze = { rgb(70, 50, 92), PLAST },
			kuze2 = { rgb(40, 34, 50), PLAST },
			reflex = { rgb(160, 255, 70), NEON },
			tmava = { rgb(34, 28, 42), PLAST },
			rukavice = { rgb(96, 200, 60), PLAST },
			rukavice2 = { rgb(150, 70, 200), PLAST },
			zdob = { rgb(190, 255, 90), NEON },
			zdob2 = { rgb(150, 70, 200), PLAST },
			cervena = { rgb(150, 70, 200), PLAST },
		},
	},
	sakura = {
		name = "Sakura",
		tool = {
			kov = { rgb(246, 240, 244), PLAST },
			drevo = { rgb(112, 66, 58), DREVO },
			akcent = { rgb(255, 150, 190), PLAST },
			zdob = { rgb(255, 170, 205), PLAST },
			zdob2 = { rgb(226, 80, 130), PLAST },
		},
		body = {
			helma = { rgb(250, 240, 244), PLAST },
			vesta = { rgb(255, 150, 190), PLAST },
			triko = { rgb(255, 246, 248), PLAST },
			kosile = { rgb(226, 80, 130), PLAST },
			kalhoty = { rgb(112, 66, 58), PLAST },
			kalhoty2 = { rgb(84, 48, 44), PLAST },
			kuze = { rgb(226, 80, 130), PLAST },
			kuze2 = { rgb(150, 44, 90), PLAST },
			reflex = { rgb(255, 250, 250), PLAST },
			tmava = { rgb(120, 50, 74), PLAST },
			rukavice = { rgb(255, 214, 228), PLAST },
			rukavice2 = { rgb(226, 80, 130), PLAST },
			zdob = { rgb(255, 170, 205), PLAST },
			zdob2 = { rgb(226, 80, 130), PLAST },
			cervena = { rgb(226, 80, 130), PLAST },
		},
	},
	phantom = {
		name = "Phantom",
		tool = {
			kov = { rgb(236, 240, 248), PLAST },
			drevo = { rgb(36, 36, 44), PLAST },
			akcent = { rgb(210, 24, 40), NEON },
			zdob = { rgb(210, 24, 40), NEON },
			zdob2 = { rgb(150, 156, 170), PLAST },
		},
		body = {
			helma = { rgb(236, 240, 248), PLAST },
			vesta = { rgb(32, 32, 40), PLAST },
			triko = { rgb(232, 234, 242), PLAST },
			kosile = { rgb(210, 24, 40), PLAST },
			kalhoty = { rgb(36, 36, 44), PLAST },
			kalhoty2 = { rgb(20, 20, 26), PLAST },
			kuze = { rgb(236, 240, 248), PLAST },
			kuze2 = { rgb(150, 156, 170), PLAST },
			reflex = { rgb(255, 40, 56), NEON },
			tmava = { rgb(18, 18, 24), PLAST },
			rukavice = { rgb(32, 32, 40), PLAST },
			rukavice2 = { rgb(210, 24, 40), NEON },
			zdob = { rgb(210, 24, 40), NEON },
			zdob2 = { rgb(150, 156, 170), PLAST },
			cervena = { rgb(210, 24, 40), PLAST },
		},
	},
} :: { [string]: { name: string, tool: { [string]: { any } }, body: { [string]: { any } } } }

-- Díly nástrojů se poznají podle tvaru, protože v ruce, v pohledu z první osoby a v obchodě se jmenují jinak.
type Role = { kind: string, name: string, color: Color3, material: Enum.Material }
local roles: { [string]: Role }? = nil
local function getRoles(): { [string]: Role }
	if not roles then
		local found = {}
		local models = ReplicatedStorage:WaitForChild("Nastroje")
		for _, kind in { "lopata", "krumpac" } do
			for _, name in { "kov", "drevo", "akcent" } do
				local part = models:WaitForChild(kind):WaitForChild(name)
				found[part.MeshId] = { kind = kind, name = name, color = part.Color, material = part.Material }
			end
		end
		roles = found
	end
	return roles :: any
end

function Skiny.kindOf(part: Instance): string?
	local role = if part:IsA("MeshPart") then getRoles()[part.MeshId] else nil
	return if role then role.kind else nil
end

-- Kopie ozdob stylu. Poloha kusu ve složce = jeho posun od počátku nástroje (u pracovníka od středu hlavy).
function Skiny.ornaments(kind: string, styleId: string): { BasePart }
	local list = {}
	local style, folder = Skiny.STYLES[styleId], script:FindFirstChild("Ozdoby")
	if style and folder then
		for _, key in { "zdob", "zdob2" } do
			local source = folder:FindFirstChild(`{kind}_{styleId}_{key}`)
			if source then
				local copy = source:Clone()
				local paint = (if kind == "pracovnik" then style.body else style.tool)[key]
				copy.Color, copy.Material = paint[1], paint[2]
				copy.CanCollide, copy.CanQuery, copy.CanTouch, copy.Massless = false, false, false, true
				copy:SetAttribute("OzdobaSkinu", kind)
				table.insert(list, copy)
			end
		end
	end
	return list
end

-- Přebarví nástroj a dá na něj ozdoby. styleId nil = obyčejný vzhled, plainMetal = barva lopaty podle levelu.
-- weldTo = k čemu ozdoby přivařit (nástroj v ruce), jinak zůstanou ukotvené.
function Skiny.dress(container: Instance, kind: string, styleId: string?, origin: CFrame, weldTo: BasePart?, plainMetal: Color3?)
	local style = if styleId then Skiny.STYLES[styleId] else nil
	for _, part in container:GetChildren() do
		if part:GetAttribute("OzdobaSkinu") == kind then
			part:Destroy()
		elseif part:IsA("MeshPart") then
			local role = getRoles()[part.MeshId]
			if role and role.kind == kind then
				local paint = if style then style.tool[role.name] else nil
				part.Color = if paint then paint[1] elseif role.name == "kov" and plainMetal then plainMetal else role.color
				part.Material = if paint then paint[2] else role.material
			end
		end
	end
	if not style then
		return
	end
	for _, copy in Skiny.ornaments(kind, styleId :: string) do
		local offset = copy.CFrame
		-- KopaniServer podle začátku jména střídá v ruce lopatu a krumpáč
		copy.Name = if kind == "krumpac" then "Krumpac_ozdoba" else "Ozdoba"
		copy.Anchored = weldTo == nil
		copy.CastShadow = weldTo ~= nil
		copy.CFrame = origin * offset
		if weldTo then
			copy.Transparency = if (container:GetAttribute("Krumpac") == true) == (kind == "krumpac") then 0 else 1
			local weld = Instance.new("Weld")
			weld.Part0, weld.Part1, weld.C0 = weldTo, copy, offset
			weld.Parent = copy
		end
		copy.Parent = container
	end
end

return Skiny
