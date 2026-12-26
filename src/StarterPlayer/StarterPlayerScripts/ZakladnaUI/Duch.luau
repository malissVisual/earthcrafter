-- Co přijde: dílky rozpracované fáze jako slabý modrý obrys. Vždy nejvýš u jedné stavby. Hotový dílek ze serveru svůj obrys smaže.
local Stav = require(script.Parent.Stav)
local Styl = require(script.Parent.Styl)
local Obrazek = require(script.Parent.Obrazek)

local Duch = {}
local BLUE = Color3.fromRGB(96, 200, 255)
local now: any = nil

local function clear()
	if now then
		now.job.stop = true
		now.connection:Disconnect()
		now.folder:Destroy()
		now = nil
	end
end

-- model = nil schová. Volá se často, předělává se jen při změně stavby nebo fáze.
function Duch.ukaz(model: Model?)
	local stage = model and Stav.faze(model)
	local pieces = model and model:FindFirstChild("Dilky")
	if not model or not stage or not pieces then
		clear()
		return
	elseif now and now.model == model and now.stage == stage then
		return
	end
	clear()
	local origin: CFrame = model:GetAttribute("Frame")
	local folder = Styl.make("Model", workspace, { Name = "ZakladnaDuch" })
	local wire = Styl.make("WireframeHandleAdornment", folder, { Adornee = workspace.Terrain, Color3 = BLUE, Thickness = 2, Transparency = 0.35, CFrame = origin })
	local state = { model = model, stage = stage, folder = folder, ghosts = {}, placed = {}, connection = nil, job = nil } :: any
	now = state
	local function placed(piece: Instance)
		if piece:GetAttribute("Faze") == stage then
			local index = piece:GetAttribute("Index") or 0
			state.placed[index] = true
			for _, part in state.ghosts[index] or {} do
				part:Destroy()
			end
			state.ghosts[index] = nil
		end
	end
	for _, piece in pieces:GetChildren() do
		placed(piece)
	end
	state.connection = pieces.ChildAdded:Connect(placed)
	state.job = Obrazek.fronta(function(job)
		local record = Obrazek.zaznam(Stav.plan(model)).stages[stage]
		for _, space in record.digs do
			local x, z, y = space.size.X / 2, space.size.Z / 2, space.size.Y / 2
			local c = space.frame.Position
			for _, level in { -y, y } do
				for side = -1, 1, 2 do
					wire:AddLine(c + Vector3.new(-x, level, side * z), c + Vector3.new(x, level, side * z))
					wire:AddLine(c + Vector3.new(side * x, level, -z), c + Vector3.new(side * x, level, z))
				end
			end
		end
		for index, piece in record.pieces do
			if not Obrazek.dal(job) then
				return
			elseif not state.placed[index] then
				local parts = Obrazek.casti(piece)
				for _, part in parts do
					part.CFrame = origin * part.CFrame
					part.Color, part.Transparency, part.Material = BLUE, 0.72, Enum.Material.SmoothPlastic
					part.Parent = folder
				end
				state.ghosts[index] = parts
			end
		end
	end, true)
end

return Duch
