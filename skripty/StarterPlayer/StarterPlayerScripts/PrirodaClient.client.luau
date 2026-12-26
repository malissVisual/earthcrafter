-- GAME LANGUAGE = ENGLISH (tenhle skript hráči žádný text neukazuje).
-- Živá příroda jen u hráče: motýli, racci, padající listí, prach ve slunci, prach od nohou na písku,
-- šplouchnutí ve vodě, kouř a jiskry ohniště, pára z komínu stroje, tiché moře a ptáci.
-- Nic nemění na serveru ani na mapě, všechno dává do složky workspace.PrirodaFx.
-- Jediné připojení na snímek (PreRender), předměty se vytvoří jednou a pak se jen přesouvají.
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

local player = Players.LocalPlayer

local STRED = Vector3.new(5, 0, 25) -- střed ostrova
local DOSAH = 260 -- dál od středu ostrova je všechno kromě nohou a vody vypnuté
local HLADINA = -4
local MIMO = CFrame.new(0, -400, 0) -- sem se uklízí nepoužité kousky
local VITR = Vector3.new(1.1, 0, 0.5)

local telefon = UserInputService.PreferredInput == Enum.PreferredInput.Touch
local POCET = {
	motyli = if telefon then 3 else 7,
	racci = if telefon then 2 else 4,
	listy = if telefon then 5 else 12,
}
local HUSTOTA = if telefon then 0.5 else 1 -- násobí množství částic

local ZVUKY = {
	more = "rbxassetid://9120621776", -- Waves Rolling 2, Pro Sound Effects
	ptaci = "rbxassetid://9112742473", -- Asylum Birds 1, Pro Sound Effects
	racek = "rbxassetid://9118858259", -- Seagull Squawks 3, Pro Sound Effects
}
local TECKA = "rbxasset://textures/particles/smoke_main.dds"

local rnd = Random.new()
local function nahodne(a: number, b: number): number
	return rnd:NextNumber(a, b)
end

-- Čisté výpočty -----------------------------------------------------------------------
local function motylPozice(cas: number, s: number, stred: Vector3): Vector3
	return stred + Vector3.new(
		2.4 * math.sin(cas * 0.7 + s) + 0.9 * math.sin(cas * 1.9 + 2 * s),
		2.1 + 0.6 * math.sin(cas * 1.3 + s) + 0.2 * math.sin(cas * 5.3 + s),
		2.4 * math.cos(cas * 0.6 + 1.7 * s) + 0.9 * math.sin(cas * 2.1 + s)
	)
end

-- Kde je racek na kruhu, kam letí a jak moc mává (0 = plachtí, 1 = mává)
local function racekStav(cas: number, r): (CFrame, number)
	local uhel = r.faze + cas * r.rychlost
	local polomer = r.polomer + 14 * math.sin(cas * 0.11 + r.faze)
	local pozice = STRED + Vector3.new(math.cos(uhel) * polomer, r.vyska + 3 * math.sin(cas * 0.23 + r.faze), math.sin(uhel) * polomer)
	local smer = Vector3.new(-math.sin(uhel), 0, math.cos(uhel)) * math.sign(r.rychlost)
	local naklon = 0.3 * math.sign(r.rychlost) -- naklání se dovnitř kruhu
	return CFrame.lookAlong(pozice, smer) * CFrame.Angles(0, 0, -naklon), math.clamp(math.sin(cas * 0.35 + r.faze) * 2, 0, 1)
end

-- Stavba kousků -----------------------------------------------------------------------
local fx = Instance.new("Folder")
fx.Name = "PrirodaFx"
fx.Parent = workspace
local letaci = Instance.new("Folder") -- motýli, racci a listy; daleko od ostrova se celá složka odpojí
letaci.Name = "Letaci"
letaci.Parent = fx

-- Zploštělá kulička: z těch jsou křídla, těla i listy, takže nikde nejsou hrany kostky
local function kulicka(velikost: Vector3, barva: Color3): Part
	local dil = Instance.new("Part")
	dil.Size = velikost
	dil.Color = barva
	dil.Material = Enum.Material.SmoothPlastic
	dil.Anchored = true
	dil.CanCollide = false
	dil.CanQuery = false
	dil.CanTouch = false
	dil.CastShadow = false
	dil.CFrame = MIMO
	local tvar = Instance.new("SpecialMesh")
	tvar.MeshType = Enum.MeshType.Sphere
	tvar.Parent = dil
	dil.Parent = letaci
	return dil
end

local drzak = Instance.new("Part") -- drží všechny body s částicemi
drzak.Name = "Castice"
drzak.Size = Vector3.one
drzak.Transparency = 1
drzak.Anchored = true
drzak.CanCollide = false
drzak.CanQuery = false
drzak.CanTouch = false
drzak.CastShadow = false
drzak.Parent = fx

local function bod(): Attachment
	local a = Instance.new("Attachment")
	a.Parent = drzak
	return a
end

local function krivka(...: number): NumberSequence -- čas, hodnota, čas, hodnota...
	local vstup, body = { ... }, {}
	for i = 1, #vstup, 2 do
		table.insert(body, NumberSequenceKeypoint.new(vstup[i], vstup[i + 1]))
	end
	return NumberSequence.new(body)
end

local function castice(rodic: Instance, vlastnosti: { [string]: any }): ParticleEmitter
	local e = Instance.new("ParticleEmitter")
	e.Enabled = false
	e.Texture = TECKA
	e.LightInfluence = 1
	for jmeno, hodnota in vlastnosti do
		(e :: any)[jmeno] = hodnota
	end
	e.Parent = rodic
	return e
end

-- Motýli
local MOTYLI_BARVY = {
	Color3.fromRGB(255, 176, 52),
	Color3.fromRGB(120, 170, 255),
	Color3.fromRGB(255, 244, 214),
	Color3.fromRGB(240, 110, 140),
}
local motyli = {}
for i = 1, POCET.motyli do
	local barva = MOTYLI_BARVY[(i - 1) % #MOTYLI_BARVY + 1]
	local tmava = barva:Lerp(Color3.fromRGB(90, 50, 40), 0.35)
	motyli[i] = {
		seed = nahodne(0, 60),
		stred = nil :: Vector3?,
		cil = nil :: Vector3?,
		smer = Vector3.zAxis,
		videt = false,
		dily = {
			kulicka(Vector3.new(0.1, 0.1, 0.5), Color3.fromRGB(58, 46, 42)),
			kulicka(Vector3.new(0.52, 0.05, 0.44), barva),
			kulicka(Vector3.new(0.52, 0.05, 0.44), barva),
			kulicka(Vector3.new(0.36, 0.05, 0.34), tmava),
			kulicka(Vector3.new(0.36, 0.05, 0.34), tmava),
		},
	}
end

-- Racci
local racci = {}
for i = 1, POCET.racci do
	local bila, seda = Color3.fromRGB(244, 244, 240), Color3.fromRGB(150, 158, 170)
	racci[i] = {
		faze = i * 1.9 + nahodne(0, 0.8),
		rychlost = (if i % 2 == 0 then -1 else 1) * nahodne(0.055, 0.085),
		polomer = 118 + i * 14,
		vyska = 30 + i * 5,
		dily = {
			kulicka(Vector3.new(0.95, 0.85, 2.9), bila), -- tělo
			kulicka(Vector3.new(0.75, 0.72, 0.95), bila), -- hlava
			kulicka(Vector3.new(0.2, 0.2, 0.7), Color3.fromRGB(247, 170, 44)), -- zobák
			kulicka(Vector3.new(0.9, 0.12, 1.1), seda), -- ocas
			kulicka(Vector3.new(2.7, 0.16, 1.15), bila), -- křídla u těla
			kulicka(Vector3.new(2.7, 0.16, 1.15), bila),
			kulicka(Vector3.new(2.7, 0.13, 0.8), seda), -- konce křídel
			kulicka(Vector3.new(2.7, 0.13, 0.8), seda),
		},
	}
end

-- Listy
local LISTY_BARVY = {
	Color3.fromRGB(126, 168, 62),
	Color3.fromRGB(176, 186, 66),
	Color3.fromRGB(226, 178, 62),
	Color3.fromRGB(206, 120, 52),
}
local listy = {}
for i = 1, POCET.listy do
	listy[i] = {
		dil = kulicka(Vector3.new(0.34, 0.04, 0.55), LISTY_BARVY[(i - 1) % #LISTY_BARVY + 1]),
		od = nil :: Vector3?,
		cas = 0,
		doba = 0,
		pad = 2,
		seed = nahodne(0, 60),
	}
end

-- Prach ve slunci: krabice kolem kamery
local prachDil = drzak:Clone()
prachDil:ClearAllChildren()
prachDil.Name = "Prach"
prachDil.Size = Vector3.new(34, 11, 34)
prachDil.Parent = fx
local prach = castice(prachDil, {
	Rate = 11 * HUSTOTA,
	Lifetime = NumberRange.new(4, 7),
	Speed = NumberRange.new(0.1, 0.35),
	SpreadAngle = Vector2.new(180, 180),
	Acceleration = Vector3.new(0.05, 0.02, 0.03),
	Size = NumberSequence.new(0.09, 0.09),
	Transparency = krivka(0, 1, 0.25, 0.35, 0.75, 0.45, 1, 1),
	Color = ColorSequence.new(Color3.fromRGB(255, 244, 208)),
	LightEmission = 0.35,
	Shape = Enum.ParticleEmitterShape.Box,
	ShapeStyle = Enum.ParticleEmitterShapeStyle.Volume,
})

-- Ohniště a komín
local ohenBod, kominBod = bod(), bod()
local ohen = {
	castice(ohenBod, { -- kouř
		Rate = 5 * HUSTOTA,
		Lifetime = NumberRange.new(4, 6),
		Speed = NumberRange.new(2, 3),
		SpreadAngle = Vector2.new(9, 9),
		Acceleration = Vector3.new(0.35, 0.15, 0.15),
		Rotation = NumberRange.new(0, 360),
		RotSpeed = NumberRange.new(-20, 20),
		Size = krivka(0, 0.7, 1, 3.6),
		Transparency = krivka(0, 1, 0.15, 0.72, 0.6, 0.86, 1, 1),
		Color = ColorSequence.new(Color3.fromRGB(198, 192, 186)),
	}),
	castice(ohenBod, { -- jiskry
		Rate = 7 * HUSTOTA,
		Lifetime = NumberRange.new(0.8, 1.9),
		Speed = NumberRange.new(3, 6),
		SpreadAngle = Vector2.new(20, 20),
		Acceleration = Vector3.new(0.8, 0.6, 0.4),
		Drag = 1,
		Size = NumberSequence.new(0.16, 0.05),
		Transparency = krivka(0, 0, 0.7, 0.1, 1, 1),
		Color = ColorSequence.new(Color3.fromRGB(255, 206, 96), Color3.fromRGB(255, 96, 36)),
		LightEmission = 1,
		LightInfluence = 0,
		Brightness = 3,
	}),
}
local komin = {
	castice(kominBod, {
		Rate = 5 * HUSTOTA,
		Lifetime = NumberRange.new(2, 3.2),
		Speed = NumberRange.new(1.6, 2.4),
		SpreadAngle = Vector2.new(7, 7),
		Acceleration = Vector3.new(0.45, 0.2, 0.2),
		Rotation = NumberRange.new(0, 360),
		RotSpeed = NumberRange.new(-25, 25),
		Size = krivka(0, 0.55, 1, 2.2),
		Transparency = krivka(0, 1, 0.12, 0.6, 0.6, 0.82, 1, 1),
		Color = ColorSequence.new(Color3.fromRGB(244, 246, 248)),
	}),
}

-- Nohy na písku a voda: pár bodů, které se střídají
local kroky, splouchy = {}, {}
for i = 1, 5 do
	kroky[i] = { bod = bod() }
	kroky[i].prach = castice(kroky[i].bod, {
		Lifetime = NumberRange.new(0.45, 0.8),
		Speed = NumberRange.new(1, 2.4),
		SpreadAngle = Vector2.new(70, 70),
		Drag = 3,
		Rotation = NumberRange.new(0, 360),
		Size = krivka(0, 0.35, 1, 1.3),
		Transparency = krivka(0, 0.55, 1, 1),
		Color = ColorSequence.new(Color3.fromRGB(226, 208, 164)),
	})
	-- kruh na hladině jsou dva půlkruhové pruhy mezi body A a B
	local a, b = bod(), bod()
	splouchy[i] = { bod = bod(), a = a, b = b, stari = nil :: number?, stred = Vector3.zero, polomer = 3, pruhy = {} }
	for strana = 1, 2 do
		local pruh = Instance.new("Beam")
		pruh.Attachment0 = if strana == 1 then a else b
		pruh.Attachment1 = if strana == 1 then b else a
		pruh.Segments = 12
		pruh.FaceCamera = false
		pruh.LightInfluence = 1
		pruh.LightEmission = 0
		pruh.Color = ColorSequence.new(Color3.fromRGB(240, 249, 250))
		pruh.Enabled = false
		pruh.Parent = drzak
		splouchy[i].pruhy[strana] = pruh
	end
	splouchy[i].kapky = castice(splouchy[i].bod, {
		Lifetime = NumberRange.new(0.4, 0.75),
		Speed = NumberRange.new(6, 12),
		SpreadAngle = Vector2.new(35, 35),
		Acceleration = Vector3.new(0, -38, 0),
		Size = NumberSequence.new(0.28, 0.1),
		Transparency = krivka(0, 0.35, 1, 0.9),
		Color = ColorSequence.new(Color3.fromRGB(226, 244, 250)),
	})
end

-- Zvuky -------------------------------------------------------------------------------
local function zvuk(id: string, hlasitost: number, opakovat: boolean, dosah: { [number]: number })
	local misto = bod()
	local prehravac = Instance.new("AudioPlayer")
	prehravac.Asset = id
	prehravac.Volume = hlasitost
	prehravac.Looping = opakovat
	prehravac.Parent = misto
	local reproduktor = Instance.new("AudioEmitter")
	reproduktor:SetDistanceAttenuation(dosah)
	reproduktor.Parent = misto
	local drat = Instance.new("Wire")
	drat.SourceInstance = prehravac
	drat.TargetInstance = reproduktor
	drat.Parent = prehravac
	return { bod = misto, prehravac = prehravac }
end
local zvukMore = zvuk(ZVUKY.more, 0.3, true, { [12] = 1, [50] = 0.4, [110] = 0.08, [170] = 0 })
local zvukPtaci = zvuk(ZVUKY.ptaci, 0.12, true, { [15] = 1, [60] = 0.5, [140] = 0 })
local zvukRacek = zvuk(ZVUKY.racek, 0.25, false, { [30] = 1, [120] = 0.4, [260] = 0 })

local function zvukyZapnute(): boolean
	return player:GetAttribute("Nast_zvuky") ~= 2 -- 2 = Off v nastavení (MenuData.SETTINGS.zvuky)
end

-- Stav --------------------------------------------------------------------------------
local cas = 0
local aktivni = true
local do01, do1, do3 = 0, 0, 0 -- kolik zbývá do dalšího pomalého kroku
local doListu, doRacka, doPresunu = 0, 15, 0
local zahony: { Vector3 } = {}
local stromy: { Vector3 } = {}
local pena = {} -- vnější pruhy pěny blízko kamery, vlní se šířkou
local penaSirky: { [Beam]: { number } } = setmetatable({}, { __mode = "k" }) :: any
local dily: { BasePart }, polohy: { CFrame } = {}, {}
local hraci: { [Player]: { draha: number, voda: boolean, odSplouchnuti: number } } = {}
local krokIndex, splouchIndex = 0, 0

local terenParametry = RaycastParams.new()
terenParametry.FilterType = Enum.RaycastFilterType.Include
terenParametry.FilterDescendantsInstances = { workspace.Terrain }
terenParametry.IgnoreWater = false
local strechaParametry = RaycastParams.new()
strechaParametry.FilterType = Enum.RaycastFilterType.Exclude

local function posun(dil: BasePart, poloha: CFrame)
	table.insert(dily, dil)
	table.insert(polohy, poloha)
end

-- Jednou za 3 s: kde jsou záhony a stromy (mapa se streamuje, tak se to může měnit)
local function najdiMista(kamera: Vector3)
	table.clear(zahony)
	table.clear(stromy)
	local priroda = workspace:FindFirstChild("OstrovPriroda")
	local kytky = priroda and priroda:FindFirstChild("Kytky")
	if kytky then
		for _, zahon in kytky:GetChildren() do
			local p = zahon:IsA("Model") and zahon:GetPivot().Position
			if p and (p - kamera).Magnitude < 75 then
				table.insert(zahony, p)
			end
		end
	end
	table.clear(pena)
	local slozkaPeny = priroda and priroda:FindFirstChild("Pena")
	if slozkaPeny then
		for _, usek in slozkaPeny:GetChildren() do
			if usek:IsA("BasePart") and (usek.Position - kamera).Magnitude < 90 then
				for _, pruh in usek:GetChildren() do
					local a0, a1 = pruh:IsA("Beam") and pruh.Attachment0, pruh:IsA("Beam") and pruh.Attachment1
					if pruh.Name == "Pena2" and a0 and a1 then
						penaSirky[pruh] = penaSirky[pruh] or { pruh.Width0, pruh.Width1 }
						-- fáze podle místa, aby na sebe sousední pruhy navazovaly
						local p0, p1 = a0.WorldPosition, a1.WorldPosition
						table.insert(pena, { pruh = pruh, sirky = penaSirky[pruh], f0 = (p0.X + p0.Z) * 0.09, f1 = (p1.X + p1.Z) * 0.09 })
					end
				end
			end
		end
	end
	local les = workspace:FindFirstChild("Les")
	if les then
		for _, strom in les:GetChildren() do
			if strom:IsA("Model") and (strom.Name == "dub" or strom.Name == "lipa" or strom.Name == "briza") then
				local p = strom:GetPivot().Position
				if (p - kamera).Magnitude < 50 then
					table.insert(stromy, p)
				end
			end
		end
	end
end

local function zapni(seznam: { ParticleEmitter }, ano: boolean)
	for _, e in seznam do
		if e.Enabled ~= ano then
			e.Enabled = ano
		end
	end
end

-- Jednou za sekundu: ohniště, komín, prach a zvuky
local function pomalyKrok(kamera: Vector3)
	local dekorace = workspace:FindFirstChild("StavenisteDekorace")
	local taborak = dekorace and dekorace:FindFirstChild("Taborak")
	local uhliky = taborak and taborak:FindFirstChild("Uhliky")
	if uhliky and uhliky:IsA("BasePart") then
		ohenBod.WorldPosition = uhliky.Position + Vector3.new(0, 0.9, 0)
	end
	zapni(ohen, aktivni and uhliky ~= nil and (ohenBod.WorldPosition - kamera).Magnitude < 130)

	local stroj = workspace:FindFirstChild("Stroj")
	local telo = stroj and stroj:FindFirstChild("Telo")
	if telo and telo:IsA("BasePart") then
		kominBod.WorldPosition = telo.CFrame * Vector3.new(3.88, 6.66, 1.3) -- ústí komína podle modelu z Blenderu
	end
	komin[1].Rate = (if stroj and stroj:GetAttribute("Selling") then 16 else 5) * HUSTOTA -- při práci víc kouří
	zapni(komin, aktivni and telo ~= nil and (kominBod.WorldPosition - kamera).Magnitude < 110)

	-- prach jen venku: nad kamerou nesmí být střecha
	local vynechat: { Instance } = { fx }
	if player.Character then
		table.insert(vynechat, player.Character)
	end
	local les = workspace:FindFirstChild("Les")
	if les then
		table.insert(vynechat, les)
	end
	strechaParametry.FilterDescendantsInstances = vynechat
	local venku = kamera.Y > HLADINA and workspace:Raycast(kamera, Vector3.new(0, 60, 0), strechaParametry) == nil
	zapni({ prach }, aktivni and venku)
	prachDil.CFrame = CFrame.new(kamera + Vector3.new(0, 1.5, 0))

	-- moře hraje z nejbližšího břehu, ptáci z nejbližšího stromu
	local ven = (kamera - STRED) * Vector3.new(1, 0, 1)
	local smer = if ven.Magnitude > 1 then ven.Unit else Vector3.xAxis
	zvukMore.bod.WorldPosition = STRED + smer * math.max(108, ven.Magnitude) + Vector3.new(0, HLADINA, 0)
	if stromy[1] then
		zvukPtaci.bod.WorldPosition = zvukPtaci.bod.WorldPosition:Lerp(stromy[1] + Vector3.new(0, 12, 0), 0.3)
	end
	local hrat = aktivni and zvukyZapnute()
	for _, z in { zvukMore, zvukPtaci } do
		if hrat and not z.prehravac.IsPlaying then
			z.prehravac:Play()
		elseif not hrat and z.prehravac.IsPlaying then
			z.prehravac:Stop()
		end
	end
end

local function splouchni(misto: Vector3, velke: boolean)
	splouchIndex = splouchIndex % #splouchy + 1
	local s = splouchy[splouchIndex]
	s.bod.WorldPosition = misto + Vector3.new(0, 0.12, 0)
	s.stred = s.bod.WorldPosition
	s.stari = 0
	s.polomer = if velke then 3.6 else 2.2
	if velke then
		s.kapky:Emit(math.ceil(16 * HUSTOTA))
	end
end

-- Desetkrát za sekundu: jeden paprsek pod každým blízkým hráčem řekne, jestli běží po písku nebo je ve vodě
local function krokHracu(dt: number, kamera: Vector3)
	for _, hrac in Players:GetPlayers() do
		local postava = hrac.Character
		local koren = postava and postava:FindFirstChild("HumanoidRootPart")
		if not koren or not koren:IsA("BasePart") or (koren.Position - kamera).Magnitude > 60 then
			continue
		end
		local stav = hraci[hrac]
		if not stav then
			stav = { draha = 0, voda = false, odSplouchnuti = 9 }
			hraci[hrac] = stav
		end
		stav.odSplouchnuti += dt
		local rychlost = (koren.AssemblyLinearVelocity * Vector3.new(1, 0, 1)).Magnitude
		local zasah = workspace:Raycast(koren.Position + Vector3.new(0, 4, 0), Vector3.new(0, -8, 0), terenParametry)
		local voda = zasah ~= nil and zasah.Material == Enum.Material.Water
		if zasah and voda and koren.Position.Y - 2.6 < zasah.Position.Y then
			if not stav.voda and stav.odSplouchnuti > 0.8 then
				splouchni(zasah.Position, true)
				stav.odSplouchnuti = 0
			elseif rychlost > 3 and stav.odSplouchnuti > 0.55 then
				splouchni(zasah.Position, false)
				stav.odSplouchnuti = 0
			end
			stav.voda = true
		else
			stav.voda = false
			if zasah and zasah.Material == Enum.Material.Sand and zasah.Position.Y > HLADINA and rychlost > 4 then
				stav.draha += rychlost * dt
				if stav.draha > 4.5 then
					stav.draha = 0
					krokIndex = krokIndex % #kroky + 1
					kroky[krokIndex].bod.WorldPosition = zasah.Position + Vector3.new(0, 0.2, 0)
					kroky[krokIndex].prach:Emit(math.ceil(5 * HUSTOTA))
				end
			end
		end
	end
end

-- Kruhy na vodě se rozbíhají a blednou
local DOBA_KRUHU = 1.1
local function rozbihejKruhy(dt: number)
	for _, s in splouchy do
		if s.stari then
			s.stari += dt
			local t = s.stari / DOBA_KRUHU
			local r = 0.5 + s.polomer * (1 - (1 - math.min(t, 1)) ^ 2)
			s.a.WorldCFrame = CFrame.fromMatrix(s.stred - Vector3.new(r, 0, 0), Vector3.zAxis, Vector3.xAxis)
			s.b.WorldCFrame = CFrame.fromMatrix(s.stred + Vector3.new(r, 0, 0), -Vector3.zAxis, -Vector3.xAxis)
			for _, pruh in s.pruhy do
				pruh.CurveSize0 = r * 4 / 3
				pruh.CurveSize1 = r * 4 / 3
				pruh.Width0 = 0.45 * (1 - 0.6 * math.min(t, 1))
				pruh.Width1 = pruh.Width0
				pruh.Transparency = NumberSequence.new(math.min(1, 0.25 + 0.75 * t))
				pruh.Enabled = t < 1
			end
			if t >= 1 then
				s.stari = nil
			end
		end
	end
end

local function pustList(list, kamera: Vector3)
	local strom = stromy[rnd:NextInteger(1, #stromy)]
	local uhel, daleko = nahodne(0, 6.28), nahodne(1.5, 6)
	local start = Vector3.new(strom.X + math.cos(uhel) * daleko, 0, strom.Z + math.sin(uhel) * daleko)
	local vyska = nahodne(9, 14)
	list.pad = nahodne(1.5, 2.3)
	local dopad = start + VITR * (vyska / list.pad)
	local zem = workspace:Raycast(dopad + Vector3.new(0, 60, 0), Vector3.new(0, -80, 0), terenParametry)
	if not zem or zem.Material == Enum.Material.Water then
		return
	end
	list.od = Vector3.new(start.X, zem.Position.Y + vyska, start.Z)
	list.doba = vyska / list.pad
	list.cas = 0
end

-- Každý snímek ------------------------------------------------------------------------
local function snimek(dt: number)
	local oko = workspace.CurrentCamera
	if not oko then
		return
	end
	dt = math.min(dt, 0.1)
	cas += dt
	local kamera = oko.CFrame.Position

	local blizko = ((kamera - STRED) * Vector3.new(1, 0, 1)).Magnitude < DOSAH
	if blizko ~= aktivni then
		aktivni = blizko
		letaci.Parent = if blizko then fx else nil
		do1 = 0
	end

	do01 -= dt
	if do01 <= 0 then
		krokHracu(0.1 - do01, kamera)
		do01 = 0.1
	end
	do3 -= dt
	if do3 <= 0 and aktivni then
		do3 = 3
		najdiMista(kamera)
	end
	do1 -= dt
	if do1 <= 0 then
		do1 = 1
		pomalyKrok(kamera)
	end
	rozbihejKruhy(dt)
	if not aktivni then
		return
	end

	table.clear(dily)
	table.clear(polohy)

	-- pěna u břehu pomalu nabíhá a ustupuje
	for _, p in pena do
		p.pruh.Width0 = p.sirky[1] * (1 + 0.22 * math.sin(cas * 0.9 + p.f0))
		p.pruh.Width1 = p.sirky[2] * (1 + 0.22 * math.sin(cas * 0.9 + p.f1))
	end

	-- motýli: každých pár vteřin si jeden vybere jiný záhon
	doPresunu -= dt
	local presun = if doPresunu <= 0 then rnd:NextInteger(1, #motyli) else 0
	if presun > 0 then
		doPresunu = nahodne(3, 6)
	end
	for i, m in motyli do
		if #zahony == 0 then
			if m.videt then
				m.videt = false
				m.stred, m.cil = nil, nil
				for _, dil in m.dily do
					posun(dil, MIMO)
				end
			end
			continue
		end
		local cil = m.cil
		if not cil or presun == i or (cil - kamera).Magnitude > 85 then
			cil = zahony[rnd:NextInteger(1, #zahony)]
			m.cil = cil
		end
		if not m.stred or (m.stred - cil :: Vector3).Magnitude > 60 then
			m.stred = cil
		end
		m.videt = true
		m.stred = m.stred:Lerp(cil, 1 - math.exp(-dt * 0.5))
		local pozice = motylPozice(cas, m.seed, m.stred)
		local kam = motylPozice(cas + 0.05, m.seed, m.stred) - pozice
		m.smer = m.smer:Lerp(kam * Vector3.new(1, 0, 1), 1 - math.exp(-dt * 8))
		local smer = if m.smer.Magnitude > 0.001 then m.smer.Unit else Vector3.zAxis
		local telo = CFrame.lookAlong(pozice, smer) * CFrame.Angles(0.25, 0, 0)
		local mavnuti = 0.35 + 0.85 * math.sin(cas * 17 + m.seed)
		local prave, leve = telo * CFrame.Angles(0, 0, mavnuti), telo * CFrame.Angles(0, 0, -mavnuti)
		posun(m.dily[1], telo)
		posun(m.dily[2], prave * CFrame.new(0.27, 0, -0.1) * CFrame.Angles(0, 0.35, 0))
		posun(m.dily[3], leve * CFrame.new(-0.27, 0, -0.1) * CFrame.Angles(0, -0.35, 0))
		posun(m.dily[4], prave * CFrame.new(0.2, 0, 0.2) * CFrame.Angles(0, -0.5, 0))
		posun(m.dily[5], leve * CFrame.new(-0.2, 0, 0.2) * CFrame.Angles(0, 0.5, 0))
	end

	-- racci
	for _, r in racci do
		local telo, sila = racekStav(cas, r)
		local uhel = 0.12 + sila * 0.5 * math.sin(cas * 7 + r.faze)
		local konec = uhel * 0.6 - 0.22
		posun(r.dily[1], telo)
		posun(r.dily[2], telo * CFrame.new(0, 0.28, -1.45))
		posun(r.dily[3], telo * CFrame.new(0, 0.2, -2.05))
		posun(r.dily[4], telo * CFrame.new(0, 0.05, 1.6))
		for strana = 0, 1 do
			local z = if strana == 0 then 1 else -1
			local rameno = telo * CFrame.new(0.2 * z, 0.2, -0.2) * CFrame.Angles(0, 0, uhel * z)
			posun(r.dily[5 + strana], rameno * CFrame.new(1.3 * z, 0, 0) * CFrame.Angles(0, -0.12 * z, 0))
			posun(r.dily[7 + strana], rameno * CFrame.new(2.35 * z, 0, 0.1) * CFrame.Angles(0, 0, konec * z) * CFrame.new(1.05 * z, 0, 0.2) * CFrame.Angles(0, -0.35 * z, 0))
		end
	end
	doRacka -= dt
	if doRacka <= 0 then
		doRacka = nahodne(25, 55)
		if zvukyZapnute() then
			zvukRacek.bod.WorldPosition = racekStav(cas, racci[1]).Position
			zvukRacek.prehravac.TimePosition = 0
			zvukRacek.prehravac:Play()
		end
	end

	-- listy: padají a kývají se, na zemi chvíli leží a pak zmizí
	doListu -= dt
	for _, list in listy do
		local od = list.od
		if not od then
			if doListu <= 0 and #stromy > 0 then
				doListu = nahodne(0.5, 1.2)
				pustList(list, kamera)
			end
			continue
		end
		list.cas += dt
		local t = math.min(list.cas, list.doba)
		if list.cas > list.doba + 3 then
			list.od = nil
			posun(list.dil, MIMO)
		elseif list.cas - dt < list.doba then -- ležící list se už nehýbe
			local s = list.seed
			local kyv = math.sin(t * 2.1 + s)
			local poloha = od + VITR * t + Vector3.new(kyv * 0.8, 0.05 - list.pad * t, math.cos(t * 1.7 + s) * 0.6)
			local naklon = if t < list.doba then 1 else 0.15
			posun(list.dil, CFrame.new(poloha) * CFrame.Angles(kyv * 0.7 * naklon, s + t * 1.4, math.cos(t * 2.1 + s) * 0.6 * naklon))
		end
	end

	if #dily > 0 then
		workspace:BulkMoveTo(dily, polohy, Enum.BulkMoveMode.FireCFrameChanged)
	end
end

Players.PlayerRemoving:Connect(function(hrac)
	hraci[hrac] = nil
end)
RunService.PreRender:Connect(snimek)
