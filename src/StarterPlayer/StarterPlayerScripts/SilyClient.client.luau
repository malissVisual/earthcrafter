-- GAME LANGUAGE = ENGLISH: every text a player can see must be in English. See ServerScriptService.README_FOR_CLAUDE.
-- Nápis FINISH BONUS po dokončení stavby. Odměnu počítá SilyServer.
local Debris = game:GetService("Debris")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local SoundService = game:GetService("SoundService")

local player = Players.LocalPlayer
local Vzhled = require(ReplicatedStorage:WaitForChild("StromVzhled"))
local powerEvent = ReplicatedStorage:WaitForChild("PowerEvent")
local new, stroke, tween = Vzhled.new, Vzhled.stroke, Vzhled.tween

local gui = new("ScreenGui", { Name = "SilyHud", ResetOnSpawn = false, DisplayOrder = 1, ZIndexBehavior = Enum.ZIndexBehavior.Sibling }, player:WaitForChild("PlayerGui"))
local output = new("AudioDeviceOutput", { Name = "SilyZvuky" }, SoundService)
local coins = new("AudioPlayer", { Asset = "rbxassetid://9113849583", Volume = 0.9, PlaybackSpeed = 0.9 }, output)
new("Wire", { SourceInstance = coins, TargetInstance = output }, coins)

powerEvent.OnClientEvent:Connect(function(kind: string, amount: any)
	if kind ~= "Finish" then
		return -- „Refused“ obsluhuje StromClient
	end
	local label = new("TextLabel", {
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.9), -- pod tabulkou DONE!
		Size = UDim2.fromOffset(600, 50),
		BackgroundTransparency = 1,
		FontFace = Vzhled.FONT,
		Text = `FINISH BONUS +{amount}`,
		TextSize = 46,
		TextColor3 = Color3.fromRGB(255, 208, 60),
	}, gui)
	local line = stroke(label, 3, Vzhled.DARK)
	local scale = new("UIScale", { Scale = 0.4 }, label)
	tween(scale, 0.3, { Scale = 1 }, Enum.EasingStyle.Back)
	if player:GetAttribute("Nast_zvuky") ~= 2 then
		coins.TimePosition = 0
		coins:Play()
	end
	task.delay(1, function()
		tween(label, 0.5, { Position = label.Position - UDim2.fromOffset(0, 60), TextTransparency = 1 })
		tween(line, 0.5, { Transparency = 1 })
	end)
	Debris:AddItem(label, 1.6)
end)
