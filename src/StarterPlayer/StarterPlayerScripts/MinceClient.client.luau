-- GAME LANGUAGE = ENGLISH: every text a player can see must be in English. See ServerScriptService.README_FOR_CLAUDE.
-- Malá odměna za každou práci: u zaměřovače vyskočí "+$" a tiše cinkne mince (přání majitele).
-- Kolik to je, rozhoduje KopaniServer. Tady se jen ukáže, o kolik peněz přibylo.
local Players = game:GetService("Players")
local SoundService = game:GetService("SoundService")
local TweenService = game:GetService("TweenService")

local COIN_SOUND = "rbxassetid://9113849583"
local JOIN = 0.3 -- co přijde takhle rychle po sobě, sečte se do jednoho nápisu
local STREAK = 1.2 -- kdo nepřestane pracovat, tomu cinká výš a výš
local LIFE = 0.75
local GOLD = Color3.fromRGB(255, 220, 102)

local player = Players.LocalPlayer
local site = workspace:WaitForChild("Site")
local gui = Instance.new("ScreenGui")
gui.Name = "MinceHud"
gui.ResetOnSpawn = false
gui.IgnoreGuiInset = true
gui.Parent = player:WaitForChild("PlayerGui")

local output = Instance.new("AudioDeviceOutput")
output.Name = "MinceZvuk"
output.Parent = SoundService
local sounds: { AudioPlayer } = {}
for index = 1, 3 do
	local audio = Instance.new("AudioPlayer")
	audio.Asset, audio.Volume = COIN_SOUND, 0.2
	audio.Parent = output
	local wire = Instance.new("Wire")
	wire.SourceInstance, wire.TargetInstance = audio, output
	wire.Parent = audio
	sounds[index] = audio
end

local label: TextLabel? = nil -- nápis, ke kterému se ještě dá přičíst
local amount, born, streak, lastGain = 0, 0, 0, 0

local function pop(gain: number)
	local now = os.clock()
	streak = if now - lastGain < STREAK then math.min(streak + 1, 40) else 0
	lastGain = now
	if label and now - born < JOIN then
		amount += gain
		label.Text = `+${amount}`
		return
	end
	amount, born = gain, now

	local hud = player.PlayerGui:FindFirstChild("CistyHud")
	local zoom = hud and hud:GetAttribute("Meritko") or 1
	local text = Instance.new("TextLabel")
	text.BackgroundTransparency = 1
	text.AnchorPoint = Vector2.new(0, 0.5)
	text.Position = UDim2.new(0.5, 34 + math.random(-6, 14), 0.5, -14)
	text.Size = UDim2.fromOffset(160, 36)
	text.FontFace = Font.new("rbxasset://fonts/families/BuilderSans.json", Enum.FontWeight.ExtraBold)
	text.TextSize = 26 + math.min(gain, 60) / 6 + 40 * ((player:GetAttribute("BuffMince") or 1) - 1)
	text.TextColor3, text.TextXAlignment = GOLD, Enum.TextXAlignment.Left
	text.Text = `+${gain}`
	local stroke = Instance.new("UIStroke")
	stroke.Thickness, stroke.Color, stroke.Transparency = 1.5, Color3.fromRGB(52, 29, 17), 0.25
	stroke.Parent = text
	local scale = Instance.new("UIScale")
	scale.Scale = 0.5 * zoom
	scale.Parent = text
	text.Parent = gui
	label = text

	TweenService:Create(scale, TweenInfo.new(0.16, Enum.EasingStyle.Back), { Scale = zoom }):Play()
	TweenService:Create(text, TweenInfo.new(LIFE, Enum.EasingStyle.Quad), { Position = text.Position - UDim2.fromOffset(0, 58 * zoom) }):Play()
	local fade = TweenInfo.new(0.3, Enum.EasingStyle.Linear, Enum.EasingDirection.Out, 0, false, LIFE - 0.3)
	TweenService:Create(text, fade, { TextTransparency = 1 }):Play()
	TweenService:Create(stroke, fade, { Transparency = 1 }):Play()
	task.delay(LIFE, function()
		if label == text then
			label = nil
		end
		text:Destroy()
	end)

	local sound = table.remove(sounds, 1) :: AudioPlayer
	table.insert(sounds, sound)
	sound.PlaybackSpeed = 1.1 + 0.03 * math.min(streak, 12)
	sound.TimePosition = 0
	sound:Play()
end

local money = player:WaitForChild("leaderstats"):WaitForChild("Money") :: IntValue
local last = money.Value
local ready = false -- načtené úspory se jako výdělek neukazují
task.spawn(function()
	repeat
		task.wait(0.2)
	until player:GetAttribute("StromStav") == "ok" or player:GetAttribute("StromStav") == "offline"
	task.wait(0.5)
	ready = true
end)
money.Changed:Connect(function(value)
	local gain = value - last
	last = value
	local phase = site:GetAttribute("Phase")
	local working = phase == "Dig" or phase == "Build" or phase == "Water"
	if ready and gain > 0 and working and not player:GetAttribute("VLobby") and not player:GetAttribute("NaZakladne") then
		pop(gain)
	end
end)
