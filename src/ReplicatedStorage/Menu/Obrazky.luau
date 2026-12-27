-- 3D ikonky z Blenderu (zdroj: Documents/RobloxIkonky). Když tu ikonka chybí, použije se plochá z ReplicatedStorage.Ikonky.
-- false = hra ještě nemá k obrázkům povolení (Requester does not have permission), ukazují se ploché ikonky.
local POVOLENO = true
-- true = nové ikonky menu (2026-12-26), false = přesně ty původní. Stejný přepínač je v ReplicatedStorage.Ikony.
local NOVE_IKONY = true
local IDS = {
	-- menu
	spin = "rbxassetid://115656547293625",
	vybaveni = "rbxassetid://99993332968760",
	odmeny = "rbxassetid://121691366606525",
	obchod = "rbxassetid://121299404386924",
	nastaveni = "rbxassetid://84270265462562",
	penize = "rbxassetid://76074247296203",
	kody = "rbxassetid://133578531531353", -- zdroj: TestLobby/blender/ui_icons.py
	-- vylepšení a lopaty
	ruce = "rbxassetid://98659830080321",
	boty = "rbxassetid://120641252290091",
	kolecko = "rbxassetid://101220775476915",
	lopata_obycejna = "rbxassetid://82671568681561",
	lopata_medena = "rbxassetid://77851276231739",
	lopata_diamantova = "rbxassetid://76973321719551",
	lopata_ohniva = "rbxassetid://117495723499283",
	lopata_zlata = "rbxassetid://71194524766196",
	-- materiály
	prkna = "rbxassetid://87824631179975",
	drevo = "rbxassetid://124796217401212",
	kamen = "rbxassetid://136774858678244",
	kachle = "rbxassetid://132337038083306",
	hlina = "rbxassetid://133443466839239",
	drny = "rbxassetid://108341719447320",
	slama = "rbxassetid://119918353288443",
	latka = "rbxassetid://101058954247262",
	-- kroky stavby
	koliky = "rbxassetid://84147633556277",
	kopat = "rbxassetid://82671568681561",
	stavet = "rbxassetid://137407695444139",
	voda = "rbxassetid://131198743691867",
	cas = "rbxassetid://100457431891162",
	hotovo = "rbxassetid://97630984748624",
	vybrat = "rbxassetid://75431515507304",
}

if NOVE_IKONY then -- zdroj: TestLobby/blender/ui_icons.py
	IDS.spin = "rbxassetid://92475111360466"
	IDS.odmeny = "rbxassetid://106638312278024"
	IDS.obchod = "rbxassetid://97958431069423" -- obyčejný strom (verze se šipkou: 115746350235420)
	IDS.nastaveni = "rbxassetid://125993282040689"
	IDS.penize = "rbxassetid://110805258764056"
end

return if POVOLENO then IDS else {}
