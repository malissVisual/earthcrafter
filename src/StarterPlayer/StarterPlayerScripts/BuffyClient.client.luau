-- GAME LANGUAGE = ENGLISH: every text a player can see must be in English. See ServerScriptService.README_FOR_CLAUDE.
-- Jemná odezva na posily ze stromu: malý bílý text pod zaměřovačem a hluboké žuchnutí velkého kopnutí.
-- O posilách rozhoduje server (modul Buffy), tady se jen čtou atributy Buff*.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local SoundService = game:GetService("SoundService")
local TweenService = game:GetService("TweenService")

local player = Players.LocalPlayer
local Vylepseni = require(ReplicatedStorage:WaitForChild("Vylepseni"))
local site = workspace:WaitForChild("Site")

local QUIET = 20 -- stejný text se neopakuje dřív než za tolik vteřin
local gui = Instance.new("ScreenGui")
gui.Name = "BuffyHud"
gui.ResetOnSpawn = false
gui.Parent = player:WaitForChild("PlayerGui")

local output = Instance.new("AudioDeviceOutput")
output.Name = "BuffyZvuk"
output.Parent = SoundService
local thump = Instance.new("AudioPlayer")
thump.Asset, thump.Volume, thump.PlaybackSpeed = "rbxassetid://9114083260", 0.6, 0.62
thump.Parent = output
local wire = Instance.new("Wire")
wire.SourceInstance, wire.TargetInstance = thump, output
wire.Parent = thump

local text = Instance.new("TextLabel")
text.AnchorPoint = Vector2.new(0.5, 0.5)
text.Size = UDim2.fromOffset(360, 24)
text.BackgroundTransparency = 1
text.FontFace = Font.new("rbxasset://fonts/families/BuilderSans.json", Enum.FontWeight.Bold)
text.TextSize = 17
text.TextColor3 = Color3.new(1, 1, 1)
text.TextTransparency = 1
text.Parent = gui
local stroke = Instance.new("UIStroke")
stroke.Thickness, stroke.Color, stroke.Transparency = 1, Color3.new(0, 0, 0), 1
stroke.Parent = text
local scale = Instance.new("UIScale")
scale.Parent = text

local saidAt: { [string]: number } = {}
local count = 0
local function say(words: string)
	local now = os.clock()
	if now - (saidAt[words] or -QUIET) < QUIET or player:GetAttribute("VLobby") or player:GetAttribute("NaZakladne") then
		return
	end
	saidAt[words] = now
	count += 1
	local mine = count
	local hud = gui.Parent and gui.Parent:FindFirstChild("CistyHud")
	scale.Scale = hud and hud:GetAttribute("Meritko") or 1
	text.Text = words
	text.Position = UDim2.new(0.5, 0, 0.5, 72)
	TweenService:Create(text, TweenInfo.new(0.2), { TextTransparency = 0.1, Position = UDim2.new(0.5, 0, 0.5, 64) }):Play()
	TweenService:Create(stroke, TweenInfo.new(0.2), { Transparency = 0.6 }):Play()
	task.delay(1.4, function()
		if mine == count then
			TweenService:Create(text, TweenInfo.new(0.5), { TextTransparency = 1 }):Play()
			TweenService:Create(stroke, TweenInfo.new(0.5), { Transparency = 1 }):Play()
		end
	end)
end

-- Zavolá started, když se atribut objeví (ne při každé změně čísla).
local function onStart(name: string, started: () -> ())
	local running = player:GetAttribute(name) ~= nil
	player:GetAttributeChangedSignal(name):Connect(function()
		local now = player:GetAttribute(name) ~= nil
		if now and not running then
			started()
		end
		running = now
	end)
end
player:GetAttributeChangedSignal("BuffDuvod"):Connect(function()
	local reason = player:GetAttribute("BuffDuvod") -- proč hráč zrovna běží rychleji
	if reason then
		say(reason)
	end
end)
onStart("BuffNaplno", function()
	say(if Vylepseni.value(player, "udusat") > 0 then "In the zone! Dirt packs tight" else "In the zone!")
end)
onStart("BuffTym", function()
	say("Crew speed!")
end)
onStart("BuffPar", function()
	say("Working together!")
end)
onStart("BuffPlny", function()
	say("Full bag bonus!")
end)

-- Velké kopnutí: atribut zmizí ve chvíli, kdy ho server provedl.
player:GetAttributeChangedSignal("BuffSilny"):Connect(function()
	if not player:GetAttribute("BuffSilny") and site:GetAttribute("Phase") == "Dig" then
		thump.TimePosition = 0
		thump:Play()
	end
end)
