-- GAME LANGUAGE = ENGLISH: every text a player can see must be in English. See ServerScriptService.README_FOR_CLAUDE.
-- Skiny za Robuxy: kdo co koupil, co má nasazené a barva nástroje v ruce. Obleky pracovníků obléká StavarServer.
-- Vlastnictví se neukládá, při každém připojení se zeptá Robloxu. Ukládá se jen, co má hráč nasazené (Skiny_v1).
local DataStoreService = game:GetService("DataStoreService")
local MarketplaceService = game:GetService("MarketplaceService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterPack = game:GetService("StarterPack")

local module = ReplicatedStorage:WaitForChild("Skiny")
local Skiny = require(module)
local MenuData = require(ReplicatedStorage:WaitForChild("Menu"):WaitForChild("MenuData"))
local request = module:WaitForChild("SkinyAkce") :: RemoteFunction

type Session = { canSave: boolean, dirty: boolean, wanted: { [string]: string }, saveId: number }
local sessions: { [Player]: Session } = {}

local store = nil
do
	local ok, result = pcall(function()
		return DataStoreService:GetDataStore("Skiny_v1")
	end)
	if ok then
		store = result
	else
		warn("SkinyServer: ukládání nejde zapnout:", result)
	end
end

local function save(player: Player)
	local session = sessions[player]
	if not session or not session.canSave or not session.dirty or not store then
		return
	end
	session.dirty = false
	local wanted = table.clone(session.wanted)
	local ok, problem = pcall(function()
		store:UpdateAsync("User_" .. player.UserId, function()
			return wanted, { player.UserId }
		end)
	end)
	if not ok then
		session.dirty = true
		warn("SkinyServer: nepovedlo se uložit:", problem)
	end
end

local function owns(player: Player, kind: string, style: string): boolean
	return player:GetAttribute(`SkinMa_{kind}_{style}`) == true
end

local function equip(player: Player, kind: string, style: string?)
	local session = sessions[player]
	if not session then
		return
	end
	session.wanted[kind] = style
	session.dirty = true
	player:SetAttribute("Skin_" .. kind, style)
	-- Uloží se až chvilku po posledním kliknutí.
	session.saveId += 1
	local mine = session.saveId
	task.delay(2, function()
		if sessions[player] == session and session.saveId == mine then
			save(player)
		end
	end)
end

request.OnServerInvoke = function(player: Player, kind: any, style: any)
	if not sessions[player] then
		return { ok = false, text = "Loading, wait a moment" }
	elseif typeof(kind) ~= "string" or not Skiny.KIND[kind] or (style ~= nil and (typeof(style) ~= "string" or not Skiny.STYLES[style])) then
		return { ok = false, text = "This does not exist" }
	elseif style and not owns(player, kind, style) then
		return { ok = false, text = "You don't own this skin yet" }
	end
	equip(player, kind, style)
	return { ok = true, text = if style then `{Skiny.STYLES[style].name} {Skiny.KIND[kind].name} equipped!` else "Back to the normal look" }
end

-- Nákup --------------------------------------------------------------------------------
local byPass: { [number]: { kind: string, style: string } } = {}
for _, kind in Skiny.KINDS do
	for _, style in Skiny.ORDER do
		local pass = Skiny.PASSES[`{kind}_{style}`]
		if pass then
			byPass[pass] = { kind = kind, style = style }
		end
	end
end

MarketplaceService.PromptGamePassPurchaseFinished:Connect(function(player, pass, bought)
	local skin = byPass[pass]
	if skin and bought and player.Parent then
		player:SetAttribute(`SkinMa_{skin.kind}_{skin.style}`, true)
		equip(player, skin.kind, skin.style)
	end
end)

local function checkPass(player: Player, pass: number, skin: { kind: string, style: string })
	for attempt = 1, 3 do
		local ok, owned = pcall(MarketplaceService.UserOwnsGamePassAsync, MarketplaceService, player.UserId, pass)
		if ok then
			if owned and player.Parent then
				player:SetAttribute(`SkinMa_{skin.kind}_{skin.style}`, true)
				local session = sessions[player]
				if session and session.wanted[skin.kind] == skin.style then
					player:SetAttribute("Skin_" .. skin.kind, skin.style)
				end
			end
			return
		end
		task.wait(attempt * 2)
	end
	warn("SkinyServer: nepovedlo se ověřit propustku", pass)
end

local function onPlayerAdded(player: Player)
	local saved, loaded = nil, false
	if store then
		for attempt = 1, 3 do
			local ok, result = pcall(function()
				return store:GetAsync("User_" .. player.UserId)
			end)
			if ok then
				saved, loaded = result, true
				break
			end
			warn("SkinyServer: nepovedlo se načíst:", result)
			task.wait(attempt)
		end
	end
	if not player.Parent then
		return
	end
	local wanted = {}
	for _, kind in Skiny.KINDS do
		local style = typeof(saved) == "table" and saved[kind]
		if typeof(style) == "string" and Skiny.STYLES[style] then
			wanted[kind] = style
		end
	end
	-- Když se data nenačetla, nesmí se ani uložit, jinak by přepsala ta dobrá.
	sessions[player] = { canSave = loaded, dirty = false, wanted = wanted, saveId = 0 }
	for pass, skin in byPass do
		task.spawn(checkPass, player, pass, skin)
	end
end
Players.PlayerAdded:Connect(onPlayerAdded)
for _, player in Players:GetPlayers() do
	task.spawn(onPlayerAdded, player)
end
Players.PlayerRemoving:Connect(function(player)
	save(player)
	sessions[player] = nil
end)
game:BindToClose(function()
	local waiting = 0
	for player in sessions do
		waiting += 1
		task.spawn(function()
			save(player)
			waiting -= 1
		end)
	end
	while waiting > 0 do
		task.wait()
	end
end)

-- Nástroj v ruce -----------------------------------------------------------------------
-- MenuServer barví čepel podle levelu (paintShovel), skin má přednost, proto se barva hlídá pořád.
local plainBlade = StarterPack:WaitForChild("Lopata"):WaitForChild("Blade").Color
local function plainMetal(player: Player): Color3
	local gear = MenuData.GEAR[player:GetAttribute("Nasazeno") or "obycejna"]
	return gear and gear.color or plainBlade
end

while true do
	for _, player in Players:GetPlayers() do
		local tool = player.Character and player.Character:FindFirstChild("Lopata")
		if not tool then
			local backpack = player:FindFirstChild("Backpack")
			tool = backpack and backpack:FindFirstChild("Lopata")
		end
		local handle, blade = tool and tool:FindFirstChild("Handle"), tool and tool:FindFirstChild("Blade")
		if handle and blade then
			local shovel, pickaxe = player:GetAttribute("Skin_lopata"), player:GetAttribute("Skin_krumpac")
			if tool:GetAttribute("SkinLopaty") ~= shovel or (shovel and blade.Color ~= Skiny.STYLES[shovel].tool.kov[1]) then
				if not blade:GetAttribute("Puvodni") then
					blade:SetAttribute("Puvodni", plainBlade) -- jinak by si MenuServer zapamatoval barvu skinu
				end
				tool:SetAttribute("SkinLopaty", shovel)
				Skiny.dress(tool, "lopata", shovel, handle.CFrame, handle, plainMetal(player))
			end
			if tool:GetAttribute("SkinKrumpace") ~= pickaxe then
				tool:SetAttribute("SkinKrumpace", pickaxe)
				Skiny.dress(tool, "krumpac", pickaxe, handle.CFrame, handle)
			end
		end
	end
	task.wait(0.3)
end
