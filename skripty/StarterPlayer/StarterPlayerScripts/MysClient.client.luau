-- Schová šipku myši, když je pohled z první osoby. Ukáže se jen tehdy, když ji něco uvolní:
-- otevřené okno nebo držený Ctrl, tedy viditelné tlačítko s Modal = true.
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

local player = Players.LocalPlayer
local playerGui = player:WaitForChild("PlayerGui")

local buttons: { [GuiButton]: boolean } = {}
local function add(instance: Instance)
	if instance:IsA("GuiButton") then
		buttons[instance] = true
	end
end
playerGui.DescendantAdded:Connect(add)
playerGui.DescendantRemoving:Connect(function(instance)
	buttons[instance :: any] = nil
end)
for _, instance in playerGui:GetDescendants() do
	add(instance)
end

local function isShown(button: GuiButton): boolean
	local current: Instance? = button
	while current and current ~= playerGui do
		if current:IsA("GuiObject") and not current.Visible then
			return false
		elseif current:IsA("ScreenGui") and not current.Enabled then
			return false
		end
		current = current.Parent
	end
	return current == playerGui
end

local function isFree(): boolean
	if player.CameraMode ~= Enum.CameraMode.LockFirstPerson then
		return true
	end
	for button in buttons do
		if button.Modal and isShown(button) then
			return true
		end
	end
	return false
end

RunService.RenderStepped:Connect(function()
	local free = isFree()
	if UserInputService.MouseIconEnabled ~= free then
		UserInputService.MouseIconEnabled = free
	end
end)
