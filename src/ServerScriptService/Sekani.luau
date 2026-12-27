-- GAME LANGUAGE = ENGLISH: every text a player can see must be in English. See ServerScriptService.README_FOR_CLAUDE.
-- Sekání trávy (druhý krok, přání majitele): na místě jámy stojí od začátku kola vysoká tráva a po kolících se poseká kosou.
-- Tady jsou jen neviditelné čtverce (Site.Trava, díly "Porost"), trávu na nich kreslí každému PorostClient.
-- Čtverců je vždy nejvýš asi MOST, u velké jámy jsou větší, takže sekání netrvá dlouho. Nic se za ně neplatí (výplata stavby se nemění).
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Stavby = require(ReplicatedStorage:WaitForChild("Stavby"))

local Sekani = {}
local MOST = 70
local SMALLEST, BIGGEST = 2, 4 -- velikost čtverce
local ENOUGH = 0.96 -- zbylé trsy spadnou samy

local site = workspace:WaitForChild("Site")
local folder = Instance.new("Folder")
folder.Name = "Trava"
folder.Parent = site
local planted, left = 0, 0

function Sekani.clear()
	folder:ClearAllChildren()
	planted, left = 0, 0
end

-- frame = střed jámy v úrovni povrchu
function Sekani.grow(id: string, frame: CFrame)
	Sekani.clear()
	local W, L = Stavby.WIDTH, Stavby.LENGTH
	local x0, z0, x1, z1, area = W, L, 0, 0, 0
	for x = 0, W - 1 do
		for z = 0, L - 1 do
			if Stavby.depthAt(id, x, z) > 0 then
				x0, z0, x1, z1 = math.min(x0, x), math.min(z0, z), math.max(x1, x + 1), math.max(z1, z + 1)
				area += 1
			end
		end
	end
	if area == 0 then
		return
	end
	local want = math.clamp(math.sqrt(area / MOST), SMALLEST, BIGGEST)
	local nx, nz = math.max(1, math.round((x1 - x0) / want)), math.max(1, math.round((z1 - z0) / want))
	local sx, sz = (x1 - x0) / nx, (z1 - z0) / nz
	folder:SetAttribute("Dosah", math.max(sx, sz) * 1.1) -- jak široko vezme jedno máchnutí
	for i = 0, nx - 1 do
		for k = 0, nz - 1 do
			local x, z = x0 + (i + 0.5) * sx, z0 + (k + 0.5) * sz
			if Stavby.depthAt(id, math.floor(x), math.floor(z)) > 0 then
				local patch = Instance.new("Part")
				patch.Name = "Porost"
				patch.Anchored = true
				patch.CanCollide, patch.CanQuery, patch.CanTouch, patch.CastShadow = false, false, false, false
				patch.Transparency = 1
				patch.Size = Vector3.new(sx, 1.6, sz)
				patch.CFrame = frame * CFrame.new(x - W / 2, 0.8, z - L / 2)
				patch.Parent = folder
				planted += 1
			end
		end
	end
	left = planted
end

-- Poseká všechno kolem místa. Fázi, nástroj, tempo a dosah hlídá KopaniServer.
function Sekani.cut(position: Vector3)
	local reach = folder:GetAttribute("Dosah") or SMALLEST
	for _, patch in folder:GetChildren() do
		local away = ((patch :: BasePart).Position - position) * Vector3.new(1, 0, 1)
		if away.Magnitude <= reach then
			patch:Destroy()
			left -= 1
		end
	end
	if planted > 0 and 1 - left / planted >= ENOUGH then
		folder:ClearAllChildren()
		left = 0
	end
end

-- Kolik je posekáno, 0 až 1.
function Sekani.done(): number
	return if planted > 0 then 1 - left / planted else 1
end

return Sekani
