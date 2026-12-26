-- GAME LANGUAGE = ENGLISH: every text a player can see must be in English. See ServerScriptService.README_FOR_CLAUDE.
-- Podstavec s kolečkem v lobby: točí se, ukazuje cenu, kolik hráči chybí, a po koupi to oslaví. Kupuje se na serveru (StromServer).
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")

local Vylepseni = require(ReplicatedStorage:WaitForChild("Vylepseni"))
local player = Players.LocalPlayer
local stand = workspace:WaitForChild("ObchodKolecko")
local base = stand:WaitForChild("Podstavec") :: BasePart
local show = stand:WaitForChild("Vystava") :: Model
local prompt = base:WaitForChild("Koupit") :: ProximityPrompt
local price = base:WaitForChild("Cedule"):WaitForChild("Cena") :: TextLabel
local money = player:WaitForChild("leaderstats"):WaitForChild("Money") :: IntValue

local GOLD, GREEN, WHITE = Color3.fromRGB(255, 222, 120), Color3.fromRGB(150, 235, 130), Color3.new(1, 1, 1)

local function dollars(amount: number): string
	local text = tostring(math.max(0, math.floor(amount)))
	local changed
	repeat
		text, changed = text:gsub("^(%d+)(%d%d%d)", "%1,%2")
	until changed == 0
	return "$" .. text
end

local function refresh()
	local owned = player:GetAttribute("MaKolecko") == true
	local missing = Vylepseni.CART_PRICE - money.Value
	prompt.Enabled = not owned
	prompt.ActionText = if missing > 0 then `You need {dollars(missing)} more` else `Buy for {dollars(Vylepseni.CART_PRICE)}`
	price.Text = if owned then "OWNED" else dollars(Vylepseni.CART_PRICE)
	price.TextColor3 = if owned then GREEN else GOLD
end

local gui = Instance.new("ScreenGui")
gui.Name = "KoleckoKoupeno"
gui.ResetOnSpawn = false
gui.Parent = player:WaitForChild("PlayerGui")
local function celebrate()
	local sparks = Instance.new("ParticleEmitter")
	sparks.Rate = 0
	sparks.Speed = NumberRange.new(12, 22)
	sparks.SpreadAngle = Vector2.new(50, 50)
	sparks.EmissionDirection = Enum.NormalId.Right -- válec leží na boku, jeho osa X míří nahoru
	sparks.Acceleration = Vector3.new(0, -28, 0)
	sparks.Lifetime = NumberRange.new(0.8, 1.5)
	sparks.Size = NumberSequence.new(0.5, 0)
	sparks.Color = ColorSequence.new(GOLD, WHITE)
	sparks.LightEmission = 0.6
	sparks.Parent = base
	sparks:Emit(70)
	task.delay(2, function()
		sparks:Destroy()
	end)

	local text = Instance.new("TextLabel")
	text.AnchorPoint = Vector2.new(0.5, 0.5)
	text.Position, text.Size = UDim2.fromScale(0.5, 0.3), UDim2.new(0.9, 0, 0, 80)
	text.BackgroundTransparency = 1
	text.FontFace = Font.new("rbxasset://fonts/families/BuilderSans.json", Enum.FontWeight.ExtraBold)
	text.TextSize, text.TextColor3, text.TextTransparency = 32, WHITE, 1
	text.TextWrapped = true
	text.Text = "Wheelbarrow unlocked!\nIt waits for you at the build site"
	text.Parent = gui
	local stroke = Instance.new("UIStroke")
	stroke.Thickness, stroke.Transparency = 1.5, 1
	stroke.Parent = text
	local quick = TweenInfo.new(0.3, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
	TweenService:Create(text, quick, { TextTransparency = 0, Position = UDim2.fromScale(0.5, 0.26) }):Play()
	TweenService:Create(stroke, quick, { Transparency = 0.5 }):Play()
	task.delay(3.5, function()
		TweenService:Create(text, quick, { TextTransparency = 1 }):Play()
		TweenService:Create(stroke, quick, { Transparency = 1 }):Play()
		task.wait(0.4)
		text:Destroy()
	end)
end

money.Changed:Connect(refresh)
player:GetAttributeChangedSignal("MaKolecko"):Connect(function()
	refresh()
	-- Při načtení uložené hry je StromStav ještě "loading", to se neslaví.
	if player:GetAttribute("MaKolecko") and player:GetAttribute("StromStav") ~= "loading" then
		celebrate()
	end
end)
refresh()

local home = show:GetPivot()
RunService.PreRender:Connect(function()
	if (workspace.CurrentCamera.CFrame.Position - home.Position).Magnitude < 120 then
		show:PivotTo(home * CFrame.Angles(0, os.clock() * 0.5, 0))
	end
end)
