--!strict
-- Vysoká tráva na místě budoucí jámy. Server (modul Sekani) dá do Site.Trava neviditelné čtverce, tady se na nich nakreslí trsy.
-- Když čtverec zmizí, tráva se podsekne a spadne.
local Debris = game:GetService("Debris")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local player = Players.LocalPlayer
local site = workspace:WaitForChild("Site")
local patches = site:WaitForChild("Trava")
local template = ReplicatedStorage:WaitForChild("TravaTrsy"):WaitForChild("trs_b")
local PER_PATCH = 3
local FALL = TweenInfo.new(0.38, Enum.EasingStyle.Quad, Enum.EasingDirection.In)
local random = Random.new()

local folder = Instance.new("Folder")
folder.Name = "VysokaTrava"
folder.Parent = workspace

type Blade = { part: BasePart, foot: CFrame, offset: CFrame }
local grown: { [Instance]: { Blade } } = {}

local function grow(patch: Instance)
	if not patch:IsA("BasePart") or grown[patch] then
		return
	end
	local list: { Blade } = {}
	grown[patch] = list
	local size = patch.Size
	for i = 1, PER_PATCH do
		local angle = (i / PER_PATCH + random:NextNumber(-0.1, 0.1)) * math.pi * 2
		local foot = patch.CFrame
			* CFrame.new(math.cos(angle) * size.X * 0.26, -size.Y / 2 - 0.04, math.sin(angle) * size.Z * 0.26)
			* CFrame.Angles(0, random:NextNumber(0, math.pi * 2), 0)
		local wide = (size.X + size.Z) / 2 * 0.42 * random:NextNumber(0.85, 1.15)
		local tall = random:NextNumber(1.7, 2.4)
		for _, source in template:GetChildren() do
			if source:IsA("BasePart") then
				local part = source:Clone()
				part.Anchored = true
				part.CanCollide, part.CanQuery, part.CanTouch, part.CastShadow = false, false, false, false
				part.Size = source.Size * Vector3.new(wide, tall, wide)
				local offset = CFrame.new(source.Position * Vector3.new(wide, tall, wide)) * source.CFrame.Rotation
				part.CFrame = foot * offset
				part.Parent = folder
				table.insert(list, { part = part, foot = foot, offset = offset })
			end
		end
	end
end

-- Zvuk kosy: krátký výřez šustění trávy (stejná nahrávka jako kroky v trávě).
local lastSound = 0
local function rustle(at: Vector3)
	if os.clock() - lastSound < 0.12 or player:GetAttribute("Nast_zvuky") == 2 then
		return
	end
	lastSound = os.clock()
	local spot = Instance.new("Attachment")
	spot.Parent = workspace.Terrain
	spot.WorldPosition = at
	local sound = Instance.new("Sound")
	sound.SoundId = "rbxassetid://9114518070"
	sound.PlaybackRegionsEnabled = true
	sound.PlaybackRegion = NumberRange.new(0.28, 0.75)
	sound.PlaybackSpeed = random:NextNumber(1.15, 1.4)
	sound.Volume = 0.7
	sound.RollOffMaxDistance = 60
	sound.Parent = spot
	sound:Play()
	Debris:AddItem(spot, 1)
end

patches.ChildAdded:Connect(grow)
patches.ChildRemoved:Connect(function(patch)
	local list = grown[patch]
	grown[patch] = nil
	if not list then
		return
	end
	local cut = site:GetAttribute("DigStage") == "Grass" and site:GetAttribute("Phase") == "Dig"
	if cut then
		rustle((patch :: BasePart).Position)
	end
	local away = -workspace.CurrentCamera.CFrame.RightVector
	local way = Vector3.new(away.X, 0, away.Z)
	way = if way.Magnitude > 0.1 then way.Unit else Vector3.xAxis
	for _, blade in list do
		if cut then
			-- Padá tam, kam jede kosa (doleva), a přitom se scvrkne do země.
			local fallen = CFrame.new(blade.foot.Position + way * 0.7) * CFrame.fromAxisAngle(Vector3.yAxis:Cross(way), math.rad(82)) * blade.foot.Rotation
			TweenService:Create(blade.part, FALL, { CFrame = fallen * blade.offset, Size = blade.part.Size * 0.45 }):Play()
			Debris:AddItem(blade.part, 0.4)
		else
			blade.part:Destroy()
		end
	end
end)
for _, patch in patches:GetChildren() do
	grow(patch)
end
