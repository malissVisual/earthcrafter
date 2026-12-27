-- GAME LANGUAGE = ENGLISH: every text a player can see must be in English. See ServerScriptService.README_FOR_CLAUDE.
-- Časovač stavby nahoře uprostřed: jak dlouho parta staví (Site.StartedAt / FinishedAt z CasStavbyServer).
-- Bílý text s jemným obrysem jako ostatní vodítka (README bod 13). Po dokončení se čas zastaví a zezlátne.
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")

local player = Players.LocalPlayer
local site = workspace:WaitForChild("Site")

local gui = Instance.new("ScreenGui")
gui.Name = "CasStavby"
gui.ResetOnSpawn = false
gui.IgnoreGuiInset = false
gui.DisplayOrder = 2
gui.Parent = player:WaitForChild("PlayerGui")

local label = Instance.new("TextLabel")
label.Name = "Cas"
label.AnchorPoint = Vector2.new(0.5, 0)
label.Position = UDim2.new(0.5, 0, 0, 6)
label.Size = UDim2.fromOffset(160, 34)
label.BackgroundTransparency = 1
label.FontFace = Font.fromEnum(Enum.Font.GothamBold)
label.TextSize = 28
label.TextColor3 = Color3.new(1, 1, 1)
label.TextTransparency = 1
label.Text = ""
label.Parent = gui
local stroke = Instance.new("UIStroke")
stroke.Thickness = 1.6
stroke.Transparency = 1
stroke.Color = Color3.fromRGB(40, 28, 18)
stroke.Parent = label

local GOLD = Color3.fromRGB(255, 214, 110)
local shown = 0 -- 0 = schované, 1 = vidět (plynulé prolínání)

local function format(seconds: number): string
	seconds = math.max(0, math.floor(seconds))
	local hours = seconds // 3600
	local minutes = (seconds % 3600) // 60
	local rest = seconds % 60
	return if hours > 0 then string.format("%d:%02d:%02d", hours, minutes, rest) else string.format("%d:%02d", minutes, rest)
end

RunService.RenderStepped:Connect(function(dt)
	local started = site:GetAttribute("StartedAt")
	local finished = site:GetAttribute("FinishedAt")
	local building = started ~= nil and not player:GetAttribute("VLobby") and not player:GetAttribute("NaZakladne") and not player:GetAttribute("VyberOtevren")
	shown = math.clamp(shown + (if building then dt else -dt) * 4, 0, 1)
	if started then
		label.Text = format((finished or workspace:GetServerTimeNow()) - started)
		label.TextColor3 = if finished then GOLD else Color3.new(1, 1, 1)
	end
	label.TextTransparency = 1 - shown * 0.95
	stroke.Transparency = 1 - shown * 0.6
end)
