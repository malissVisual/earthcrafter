-- GAME LANGUAGE = ENGLISH: every text a player can see must be in English. See ServerScriptService.README_FOR_CLAUDE.
-- Uvítání po připojení: pár vteřin záběrů jako z dronu a nápis, pak kamera doletí k hráči. Kliknutí ho přeskočí.
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local SoundService = game:GetService("SoundService")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")

local LOBBY_X = 290 -- stejná hranice jako v KopaniClient
local FONT = Font.new("rbxasset://fonts/families/BuilderSans.json", Enum.FontWeight.ExtraBold)
local DARK = Color3.fromRGB(38, 28, 24)
local v3 = Vector3.new
local LAST = 1.9 -- přílet k hráči

-- { čas, odkud, kam, na co kouká na začátku, na co na konci }
local SITE = { 1.8, v3(-22, 33, 53), v3(-14, 18, 45), v3(2, 0, 22), v3(3, 1, 16) }
local LOBBY = {
	{ 1.9, v3(640, 40, 78), v3(606, 27, 62), v3(579, 8, -10), v3(576, 6, -16) },
	{ 1.8, v3(546, 7, 26), v3(566, 8, 22), v3(534, 9, -22), v3(612, 11, -26) },
}

local Dron = {}
Dron.SITE, Dron.LOBBY = SITE, LOBBY

-- Schová ostatní okna (kromě keep, podle jména). Vrací funkci, která je zase ukáže. Používá ji i KonecClient.Oblet.
function Dron.hideOthers(gui: Instance, keep: { [string]: boolean }): () -> ()
	local wanted: { [ScreenGui]: boolean } = {}
	local links = {}
	local function take(item: Instance)
		if item:IsA("ScreenGui") and not keep[item.Name] and wanted[item] == nil then
			wanted[item] = item.Enabled
			item.Enabled = false
			table.insert(links, item:GetPropertyChangedSignal("Enabled"):Connect(function()
				if item.Enabled then -- jiný skript ho mezitím chtěl ukázat
					wanted[item] = true
					item.Enabled = false
				end
			end))
		end
	end
	for _, item in gui:GetChildren() do
		take(item)
	end
	table.insert(links, gui.ChildAdded:Connect(take))
	return function()
		for _, link in links do
			link:Disconnect()
		end
		for item, enabled in wanted do
			if item.Parent then
				item.Enabled = enabled
			end
		end
	end
end

-- Ztiší všechno kromě hudby (přehrávače Hudba1, Hudba2... z MenuClient). Vrací funkci, která zvuky plynule vrátí.
function Dron.quiet(): () -> ()
	local wanted: { [any]: number } = {}
	local links = {}
	local function take(item: Instance)
		if (item:IsA("AudioPlayer") or item:IsA("Sound")) and wanted[item] == nil and not item.Name:match("^Hudba%d*$") then
			local sound = item :: any
			wanted[sound] = sound.Volume
			sound.Volume = 0
			table.insert(links, sound:GetPropertyChangedSignal("Volume"):Connect(function()
				if sound.Volume > 0 then -- jiný skript mezitím nastavil hlasitost
					wanted[sound] = sound.Volume
					sound.Volume = 0
				end
			end))
		end
	end
	for _, place in { workspace, SoundService, Players.LocalPlayer } :: { Instance } do
		-- defer: nový přehrávač dostane jméno a hlasitost až po vložení
		table.insert(links, place.DescendantAdded:Connect(function(item)
			if item:IsA("AudioPlayer") or item:IsA("Sound") then
				task.defer(take, item)
			end
		end))
		for _, item in place:GetDescendants() do
			take(item)
		end
	end
	return function()
		for _, link in links do
			link:Disconnect()
		end
		for sound, volume in wanted do
			if sound.Parent then
				TweenService:Create(sound, TweenInfo.new(0.8), { Volume = volume }):Play()
			end
		end
	end
end

-- Ruce z pohledu první osoby visí na kameře, v záběru z dronu nemají být.
function Dron.hideHands(hidden: boolean)
	for _, part in workspace.CurrentCamera:GetDescendants() do
		if part:IsA("BasePart") then
			part.LocalTransparencyModifier = if hidden then 1 else 0
		end
	end
end

-- Čeká, dokud let neskončí.
function Dron.play(make: any, gui: ScreenGui)
	local player = Players.LocalPlayer
	local camera = workspace.CurrentCamera
	local cover = make("CanvasGroup", gui, { Name = "Dron", Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1 })
	local top = make("Frame", cover, { Size = UDim2.fromScale(1, 0.09), BackgroundColor3 = Color3.new(0, 0, 0) })
	local bottom = make("Frame", cover, { AnchorPoint = Vector2.new(0, 1), Position = UDim2.fromScale(0, 1), Size = UDim2.fromScale(1, 0.09), BackgroundColor3 = Color3.new(0, 0, 0) })
	local function line(value: string, y: number, height: number, color: Color3, stroke: number): TextLabel
		local label = make("TextLabel", cover, {
			AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, y), Size = UDim2.fromScale(0.86, height),
			BackgroundTransparency = 1, FontFace = FONT, TextScaled = true, TextColor3 = color, Text = value,
		})
		make("UIStroke", label, { Thickness = stroke, Color = DARK })
		return label
	end
	local small = line(`WELCOME, {string.upper(player.DisplayName)}!`, 0.62, 0.06, Color3.new(1, 1, 1), 3)
	local big = line("LET'S GET TO WORK!", 0.74, 0.15, Color3.fromRGB(255, 208, 60), 5)
	local bigScale = make("UIScale", big, { Scale = 0 })
	local touch = UserInputService.PreferredInput == Enum.PreferredInput.Touch
	local pad = UserInputService.PreferredInput == Enum.PreferredInput.Gamepad
	local skip = line(if touch then "TAP TO SKIP" elseif pad then "PRESS A TO SKIP" else "CLICK TO SKIP", 0.955, 0.032, Color3.fromRGB(210, 205, 200), 0)

	local shots = table.clone(LOBBY)
	local site = workspace:FindFirstChild("Site")
	if site and site:FindFirstChild("Ground") and workspace:FindFirstChild("StavenisteDekorace") then
		table.insert(shots, 1, SITE) -- stavba už je načtená, ukáže se i ta
	end
	local before = 0
	for _, shot in shots do
		before += shot[1]
	end
	local total = before + LAST

	local lobbyFov = camera.FieldOfView
	local show = Dron.hideOthers(gui.Parent :: Instance, { [gui.Name] = true })
	local t = 0
	local skipLink = UserInputService.InputBegan:Connect(function(input)
		local kind = input.UserInputType
		if t > 0.4 and (kind == Enum.UserInputType.MouseButton1 or kind == Enum.UserInputType.Touch or input.KeyCode == Enum.KeyCode.ButtonA) then
			t = math.max(t, total)
		end
	end)
	local finished = false
	camera.CameraType = Enum.CameraType.Scriptable
	RunService:BindToRenderStep("DronUvitani", Enum.RenderPriority.Last.Value, function(delta)
		t += math.min(delta, 0.05)
		camera.CameraType = Enum.CameraType.Scriptable
		Dron.hideHands(true)
		local character = player.Character
		local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
		local fov = if root and root.Position.X > LOBBY_X then lobbyFov else player:GetAttribute("Fov") or 85
		if t >= total then
			finished = true
			return
		end
		if t < before then
			local start = 0
			for _, shot in shots do
				if t < start + shot[1] then
					local k = (t - start) / shot[1]
					camera.CFrame = CFrame.lookAt(shot[2]:Lerp(shot[3], k), shot[4]:Lerp(shot[5], k)) * CFrame.Angles(0, 0, math.rad(3 * (0.5 - k)))
					break
				end
				start += shot[1]
			end
			camera.FieldOfView = 62
		elseif root then
			local k = (t - before) / LAST
			k = 1 - (1 - k) ^ 3
			local flat = root.CFrame.LookVector * v3(1, 0, 1)
			flat = if flat.Magnitude > 0.01 then flat.Unit else v3(0, 0, -1)
			local head = root.Position + v3(0, 1.5, 0)
			local final = if root.Position.X > LOBBY_X then head - flat * 11.5 + v3(0, 3.5, 0) else head
			local eye = (head - flat * 34 + v3(0, 26, 0)):Lerp(final, k)
			local look = head:Lerp(if final == head then head + flat * 20 else head, k)
			camera.CFrame = CFrame.lookAt(eye, look)
			camera.FieldOfView = 62 + (fov - 62) * k
		end
		local leave = math.clamp((t - total + 0.7) / 0.6, 0, 1)
		top.Position, bottom.Position = UDim2.fromScale(0, -0.09 * leave), UDim2.fromScale(0, 1 + 0.09 * leave)
		cover.GroupTransparency = leave
		local pop = math.clamp((t - 0.8) / 0.4, 0, 1)
		bigScale.Scale = math.max(0.001, 1 + 2.7 * (pop - 1) ^ 3 + 1.7 * (pop - 1) ^ 2)
		big.Visible = pop > 0
		small.TextTransparency = 1 - math.clamp((t - 0.35) / 0.4, 0, 1);
		(small:FindFirstChildOfClass("UIStroke") :: UIStroke).Transparency = small.TextTransparency
		skip.Visible = t > 0.8
	end)
	while not finished do
		task.wait()
	end
	RunService:UnbindFromRenderStep("DronUvitani")
	skipLink:Disconnect()
	Dron.hideHands(false)
	local character = player.Character
	camera.FieldOfView = if character and character:GetPivot().Position.X > LOBBY_X then lobbyFov else player:GetAttribute("Fov") or 85
	camera.CameraType = Enum.CameraType.Custom
	show()
	cover:Destroy()
end

return Dron
