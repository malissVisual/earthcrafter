-- Skin na nástroji v pohledu z první osoby. Model PohledRuce staví KopaniClient, tady se jen přebarví a dostane ozdoby.
-- Rukávy mají barvu trika podle skinu pracovníka.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local player = Players.LocalPlayer
local Skiny = require(ReplicatedStorage:WaitForChild("Skiny"))
local MenuData = require(ReplicatedStorage:WaitForChild("Menu"):WaitForChild("MenuData"))

local SLEEVE = Color3.fromRGB(70, 98, 148) -- stejná jako SLEEVE v KopaniClient
local CUFF = SLEEVE:Lerp(Color3.new(1, 1, 1), 0.25)
local function same(a: Color3, b: Color3): boolean
	return math.abs(a.R - b.R) + math.abs(a.G - b.G) + math.abs(a.B - b.B) < 0.02
end

local function paint(view: Instance)
	local kind = nil
	for _, part in view:GetChildren() do
		kind = kind or Skiny.kindOf(part)
	end
	if kind then
		local style = player:GetAttribute("Skin_" .. kind)
		if style or view:GetAttribute("Skin") then
			view:SetAttribute("Skin", true)
			local gear = MenuData.GEAR[player:GetAttribute("Nasazeno") or "obycejna"]
			Skiny.dress(view, kind, style, (view :: Model):GetPivot(), nil, if kind == "lopata" and gear then gear.color else nil)
		end
	end
	local worker = Skiny.STYLES[player:GetAttribute("Skin_pracovnik") or ""]
	for _, part in view:GetChildren() do
		if part:IsA("BasePart") and not Skiny.kindOf(part) and not part:GetAttribute("OzdobaSkinu") then
			local sleeve = part:GetAttribute("Rukav") or (if same(part.Color, SLEEVE) then "triko" elseif same(part.Color, CUFF) then "kosile" else nil)
			if sleeve then
				part:SetAttribute("Rukav", sleeve)
				part.Color = if worker then worker.body[sleeve][1] elseif sleeve == "triko" then SLEEVE else CUFF
			end
		end
	end
end

local VIEWS = { PohledRuce = true, PohledMaterial = true, PohledRuka = true }
local function repaint()
	for _, child in workspace.CurrentCamera:GetChildren() do
		if VIEWS[child.Name] then
			paint(child)
		end
	end
end
local watching: RBXScriptConnection? = nil
local function watch()
	if watching then
		watching:Disconnect()
	end
	watching = workspace.CurrentCamera.ChildAdded:Connect(function(child)
		if VIEWS[child.Name] then
			paint(child)
		end
	end)
	repaint()
end
workspace:GetPropertyChangedSignal("CurrentCamera"):Connect(watch)
watch()
for _, kind in Skiny.KINDS do
	player:GetAttributeChangedSignal("Skin_" .. kind):Connect(repaint)
end
