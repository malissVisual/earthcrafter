-- GAME LANGUAGE = ENGLISH: every text a player can see must be in English. See ServerScriptService.README_FOR_CLAUDE.
-- Malé ikonky posil s odpočtem a tlačítko na pletení lana. Čísla čte z atributů Boost_<id> na hráči.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UI = script.Parent.Parent:WaitForChild("ZakladnaUI")
local Stav = require(UI:WaitForChild("Stav"))
local Styl = require(UI:WaitForChild("Styl"))
local Ikony = require(UI:WaitForChild("Ikony"))
local Efekt = require(script.Parent:WaitForChild("Efekt"))
local Zakladna = ReplicatedStorage:WaitForChild("Zakladna")
local Pravidla = require(Zakladna:WaitForChild("Hospodarstvi"))
local Suroviny = require(Zakladna:WaitForChild("Suroviny"))

local Posily = {}
local make = Styl.make
local ENDING = 15 -- posledních pár vteřin bliká

local row: Frame
local rowScale: UIScale, ropeScale: UIScale
local rope: TextButton
local leavesText: TextLabel, ropeText: TextLabel
local pills: { [string]: { frame: Frame, label: TextLabel, last: number } } = {}

local function resize()
	local size, touch = Efekt.vrstva().AbsoluteSize, Stav.vstup() == "touch"
	local scale = math.clamp(math.min(size.X / 1150, size.Y / 640), 0.6, 1.15)
	rowScale.Scale = math.max(scale, 0.7)
	row.Position = UDim2.new(0, 12, 0, (if touch then 112 else 90) + 104 * math.clamp(size.Y / 720, 0.62, 1) + 12) -- pod radou (Hud.resize)
	if touch then -- pod tlačítka BUILD a LOBBY (Hud.resize)
		ropeScale.Scale = math.max(scale, 0.7)
		rope.AnchorPoint, rope.Position = Vector2.new(1, 0), UDim2.new(1, -10, 0, 54 * scale + 28 + 56 * (math.max(scale, 0.8) + math.max(scale, 0.7)))
	else
		ropeScale.Scale = scale
		rope.AnchorPoint, rope.Position = Vector2.new(0, 1), UDim2.new(0, 16, 1, -152)
	end
end

function Posily.obnov(atBase: boolean, busy: boolean)
	local now = workspace:GetServerTimeNow()
	row.Visible = atBase
	for _, id in Pravidla.BOOST_ORDER do
		local pill, left = pills[id], (Stav.player:GetAttribute("Boost_" .. id) or 0) - now
		if left > 0 then
			left = math.ceil(left)
			pill.label.Text = string.format("%d:%02d", left // 60, left % 60)
			pill.label.TextColor3 = if left <= ENDING and left % 2 == 0 then Styl.RED else Styl.DARK
			if not pill.frame.Visible or left > pill.last + 5 then -- nová nebo prodloužená posila poskočí
				local zoom = pill.frame:FindFirstChildOfClass("UIScale") :: UIScale
				zoom.Scale = 1.35
				Styl.tween(zoom, 0.4, Enum.EasingStyle.Back, { Scale = 1 })
			end
			pill.last = left
		end
		pill.frame.Visible = left > 0
	end
	local need, makes = Pravidla.ROPE.need.leaves, Pravidla.ROPE.makes
	local have, limit = Stav.mam("leaves"), Stav.player:GetAttribute("SurLimit") or Suroviny.START_LIMIT
	rope.Visible = atBase and not busy and have >= need and Stav.mam("rope") < limit
	local times = math.clamp(have // need, 1, Pravidla.ROPE.atOnce)
	leavesText.Text, ropeText.Text = `{need * times}  →`, tostring(makes * times)
end

function Posily.start(craft: InputAction)
	local gui = Efekt.vrstva()
	row = Styl.holder(gui, UDim2.new(), UDim2.fromOffset(500, 40))
	row.Name = "Posily"
	rowScale = make("UIScale", row, {})
	Styl.rada(row, 8, Enum.HorizontalAlignment.Left)
	for order, id in Pravidla.BOOST_ORDER do
		local def = Pravidla.BOOSTS[id]
		local pill = Styl.box(row, UDim2.new(), UDim2.fromOffset(92, 38), Styl.CREAM, 3, 19)
		pill.LayoutOrder, pill.Visible = order, false
		make("UIScale", pill, {})
		local badge = Styl.box(pill, UDim2.fromOffset(3, 3), UDim2.fromOffset(32, 32), def.color, 0, 16)
		Styl.text(badge, UDim2.new(), UDim2.fromScale(1, 1), 20, Styl.WHITE, def.icon)
		pills[id] = { frame = pill, label = Styl.text(pill, UDim2.fromOffset(38, 0), UDim2.new(1, -46, 1, 0), 19, Styl.DARK, ""), last = 0 }
	end

	rope = make("TextButton", gui, { Name = "Lano", Text = "", AutoButtonColor = false, BackgroundColor3 = Styl.CREAM, Size = UDim2.fromOffset(0, 50), AutomaticSize = Enum.AutomaticSize.X, Visible = false })
	Styl.kulate(rope, 16)
	Styl.obrys(rope, 3)
	Styl.okraj(rope, 12, 0)
	Styl.rada(rope, 9)
	ropeScale = make("UIScale", rope, {})
	local words = Styl.holder(rope, UDim2.new(), UDim2.fromOffset(124, 50))
	Styl.text(words, UDim2.fromOffset(0, 5), UDim2.new(1, 0, 0, 18), 17, Styl.BROWN, "MAKE ROPE")
	Ikony.nakresli(words, UDim2.fromOffset(2, 23), 23, "leaves")
	leavesText = Styl.text(words, UDim2.fromOffset(28, 22), UDim2.fromOffset(48, 24), 20, Styl.DARK, "", "l")
	Ikony.nakresli(words, UDim2.fromOffset(80, 23), 23, "rope")
	ropeText = Styl.text(words, UDim2.fromOffset(107, 22), UDim2.fromOffset(18, 24), 20, Styl.DARK, "", "l")
	Styl.klavesa(rope, UDim2.new(), craft).LayoutOrder = 2
	;(craft:WaitForChild("Dotyk") :: InputBinding).UIButton = rope

	gui:GetPropertyChangedSignal("AbsoluteSize"):Connect(resize)
	Stav.priZmeneVstupu(resize)
	resize()
end

return Posily
