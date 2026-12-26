-- Ikony surovin kreslené z tvarů UI. Emoji dřeva, kamene a lana v písmu Robloxu chybí, tohle je všude stejné.
-- Ikony.nakresli(rodič, poloha, velikost v pixelech, id suroviny)
local Ikony = {}

local DARK = Color3.fromRGB(52, 36, 26)
local rgb = Color3.fromRGB
-- dílek: střed x, y, šířka, výška (0 až 1), otočení, barva, kulatost (0.5 = ovál), bez obrysu
local SHAPES: { [string]: { { any } } } = {
	bamboo = {
		{ 0.72, 0.24, 0.44, 0.17, -28, rgb(104, 196, 84), 0.5 }, { 0.76, 0.5, 0.42, 0.17, 24, rgb(86, 172, 72), 0.5 },
		{ 0.2, 0.36, 0.2, 0.36, 0, rgb(170, 206, 84), 0.25 }, { 0.2, 0.74, 0.2, 0.36, 0, rgb(150, 190, 72), 0.25 },
		{ 0.48, 0.18, 0.22, 0.3, 0, rgb(186, 220, 96), 0.25 }, { 0.48, 0.5, 0.22, 0.32, 0, rgb(170, 206, 84), 0.25 }, { 0.48, 0.82, 0.22, 0.3, 0, rgb(150, 190, 72), 0.25 },
	},
	wood = {
		{ 0.5, 0.29, 0.46, 0.46, 0, rgb(236, 190, 124), 0.5 }, { 0.5, 0.29, 0.2, 0.2, 0, rgb(178, 116, 64), 0.5, true },
		{ 0.26, 0.7, 0.46, 0.46, 0, rgb(226, 176, 108), 0.5 }, { 0.26, 0.7, 0.2, 0.2, 0, rgb(168, 106, 58), 0.5, true },
		{ 0.74, 0.7, 0.46, 0.46, 0, rgb(226, 176, 108), 0.5 }, { 0.74, 0.7, 0.2, 0.2, 0, rgb(168, 106, 58), 0.5, true },
	},
	leaves = {
		{ 0.7, 0.62, 0.34, 0.7, -38, rgb(72, 156, 62), 0.5 },
		{ 0.44, 0.44, 0.42, 0.92, 40, rgb(116, 204, 86), 0.5 }, { 0.42, 0.47, 0.06, 0.84, 40, rgb(58, 128, 50), 0.5, true },
		{ 0.34, 0.36, 0.05, 0.24, -6, rgb(58, 128, 50), 0.5, true }, { 0.56, 0.44, 0.05, 0.24, 86, rgb(58, 128, 50), 0.5, true },
	},
	stone = {
		{ 0.42, 0.52, 0.74, 0.68, -6, rgb(160, 166, 176), 0.3 }, { 0.35, 0.36, 0.34, 0.14, -14, rgb(208, 213, 220), 0.5, true },
		{ 0.76, 0.72, 0.42, 0.38, 8, rgb(134, 140, 152), 0.32 },
	},
	clay = {
		{ 0.5, 0.72, 0.92, 0.42, 0, rgb(190, 96, 58), 0.45 }, { 0.6, 0.48, 0.52, 0.42, 10, rgb(204, 110, 68), 0.45 },
		{ 0.36, 0.4, 0.46, 0.42, -8, rgb(220, 126, 80), 0.45 }, { 0.32, 0.31, 0.2, 0.1, -12, rgb(246, 168, 122), 0.5, true },
	},
	rope = {
		{ 0.8, 0.86, 0.36, 0.15, 24, rgb(206, 164, 100), 0.5 },
		{ 0.5, 0.74, 0.8, 0.24, 0, rgb(206, 164, 100), 0.5 }, { 0.5, 0.5, 0.9, 0.24, 0, rgb(222, 182, 116), 0.5 }, { 0.5, 0.26, 0.8, 0.24, 0, rgb(238, 202, 138), 0.5 },
		{ 0.32, 0.26, 0.05, 0.2, 30, rgb(168, 122, 66), 0.5, true }, { 0.56, 0.26, 0.05, 0.2, 30, rgb(168, 122, 66), 0.5, true },
		{ 0.42, 0.5, 0.05, 0.2, 30, rgb(168, 122, 66), 0.5, true }, { 0.68, 0.5, 0.05, 0.2, 30, rgb(168, 122, 66), 0.5, true },
		{ 0.32, 0.74, 0.05, 0.2, 30, rgb(168, 122, 66), 0.5, true }, { 0.56, 0.74, 0.05, 0.2, 30, rgb(168, 122, 66), 0.5, true },
	},
	brick = {
		{ 0.5, 0.32, 0.5, 0.32, 0, rgb(232, 104, 72), 0.14 }, { 0.25, 0.68, 0.48, 0.32, 0, rgb(210, 84, 58), 0.14 }, { 0.75, 0.68, 0.48, 0.32, 0, rgb(210, 84, 58), 0.14 },
		{ 0.42, 0.25, 0.22, 0.06, 0, rgb(255, 156, 124), 0.5, true },
	},
	iron = {
		{ 0.5, 0.54, 0.88, 0.76, -5, rgb(104, 108, 124), 0.3 },
		{ 0.32, 0.42, 0.24, 0.24, 45, rgb(232, 240, 250), 0.1 }, { 0.66, 0.36, 0.18, 0.18, 45, rgb(196, 212, 232), 0.1 }, { 0.6, 0.7, 0.26, 0.26, 45, rgb(214, 226, 242), 0.1 },
	},
}

function Ikony.nakresli(parent: Instance?, position: UDim2, size: number, id: string): Frame
	local icon = Instance.new("Frame")
	icon.Name, icon.Position, icon.Size, icon.BackgroundTransparency = "Ikona", position, UDim2.fromOffset(size, size), 1
	for _, shape in SHAPES[id] or {} do
		local piece = Instance.new("Frame")
		piece.AnchorPoint = Vector2.new(0.5, 0.5)
		piece.Position, piece.Size = UDim2.fromScale(shape[1], shape[2]), UDim2.fromScale(shape[3], shape[4])
		piece.Rotation, piece.BackgroundColor3, piece.BorderSizePixel = shape[5], shape[6], 0
		local corner = Instance.new("UICorner")
		corner.CornerRadius = UDim.new(shape[7], 0)
		corner.Parent = piece
		if not shape[8] and size >= 22 then -- malé ikony by obrys zalil
			local line = Instance.new("UIStroke")
			line.Color, line.Thickness = DARK, math.max(1, size / 24)
			line.Parent = piece
		end
		piece.Parent = icon
	end
	icon.Parent = parent
	return icon
end

return Ikony
