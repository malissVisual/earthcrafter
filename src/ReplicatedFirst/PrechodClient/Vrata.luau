-- GAME LANGUAGE = ENGLISH: every text a player can see must be in English. See ServerScriptService.README_FOR_CLAUDE.
-- Plechová vrata stavby (obrázky z Blenderu, zdroj Documents/RobloxIkonky/vrata.py). Bouchnou, spadne cedule, pak zámek a rozjedou se.
local GuiService = game:GetService("GuiService")

local CLOSE_TIME = 0.45
local UNLOCK, JOLT, SLIDE = 0.45, 0.15, 0.85 -- spadne zámek, vrata sebou cuknou, rozjedou se
local LEFT, RIGHT = "rbxassetid://114159441751397", "rbxassetid://109706345670036"
local SIGN, LOCK = "rbxassetid://93534635940464", "rbxassetid://76956120851942"
local FONT = Font.new("rbxasset://fonts/families/BuilderSans.json", Enum.FontWeight.ExtraBold)

local Vrata = {}
Vrata.IMAGES = { LEFT, RIGHT, SIGN, LOCK }

function Vrata.new(make: any, gui: Instance, onSlam: () -> ())
	local cover = make("CanvasGroup", gui, { Name = "Vrata", Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, Visible = false, ZIndex = 2 })
	local function picture(id: string, anchor: Vector2, z: number): ImageLabel
		return make("ImageLabel", cover, { AnchorPoint = anchor, BackgroundTransparency = 1, Image = id, ZIndex = z })
	end
	local function shadow(): Frame
		local frame = make("Frame", cover, { Size = UDim2.fromScale(0.05, 1), BackgroundColor3 = Color3.new(0, 0, 0) })
		make("UIGradient", frame, { Transparency = NumberSequence.new(0.35, 1) })
		return frame
	end
	local leftShade, rightShade = shadow(), shadow()
	rightShade.AnchorPoint = Vector2.new(1, 0)
	rightShade:FindFirstChildOfClass("UIGradient").Rotation = 180
	local left, right = picture(LEFT, Vector2.new(1, 0.5), 2), picture(RIGHT, Vector2.new(0, 0.5), 2)
	local lock, sign = picture(LOCK, Vector2.new(0.5, 0.5), 3), picture(SIGN, Vector2.new(0.5, 0), 4)
	local label = make("TextLabel", sign, {
		AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.783), Size = UDim2.fromScale(0.58, 0.19),
		BackgroundTransparency = 1, FontFace = FONT, TextScaled = true, TextColor3 = Color3.fromRGB(255, 205, 80), Text = "", ZIndex = 5,
	})
	local dust = {}
	for i = 1, 14 do
		dust[i] = {
			image = make("ImageLabel", cover, {
				AnchorPoint = Vector2.new(0.5, 0.5), BackgroundTransparency = 1, Image = "rbxasset://textures/particles/smoke_main.dds",
				ImageColor3 = Color3.fromRGB(206, 188, 158), ImageTransparency = 1, Rotation = math.random(0, 360), ZIndex = 6,
			}),
			x = (math.random() - 0.5) * 0.1, y = 0.5 + (math.random() - 0.4) * 0.9,
			vx = (math.random() - 0.5) * 1.1, size = 0.14 + math.random() * 0.16,
		}
	end

	local self = {}
	local closed, opening, shutAt, gap = 0, nil :: number?, nil :: number?, 1

	function self.setText(value: string)
		label.Text = value
	end
	function self.isShown(): boolean
		return closed > 0
	end
	-- Hned zavřít (hráč už je jinde).
	function self.snap()
		if closed < 1 or opening then
			shutAt = nil
		end
		closed, opening = 1, nil
	end
	function self.update(delta: number, hold: boolean)
		local now = os.clock()
		if hold then
			if opening then
				closed, opening, shutAt = math.sqrt(math.clamp(1 - gap, 0, 1)), nil, nil
			end
			closed = math.min(1, closed + delta / CLOSE_TIME)
		elseif closed >= 1 then
			opening = (opening or 0) + math.min(delta, 0.05)
			if opening :: number >= UNLOCK + JOLT + SLIDE then
				closed, opening, shutAt = 0, nil, nil
			end
		else
			closed = math.max(0, closed - delta / CLOSE_TIME) -- start se odložil dřív, než se zavřelo
		end
		cover.Visible = closed > 0
		if closed <= 0 then
			return
		end
		if closed >= 1 and not shutAt then
			shutAt = now
			onSlam()
		end
		local since = if shutAt then now - shutAt else 0
		local open = opening or 0
		if opening then
			local q = math.clamp((open - UNLOCK - JOLT) / SLIDE, 0, 1)
			local jolt = 0.018 * math.clamp((open - UNLOCK) / 0.08, 0, 1)
			gap = jolt + (1 - jolt) * q * q * (3 - 2 * q)
		else
			gap = 1 - closed * closed
		end
		local calm = GuiService.ReducedMotionEnabled
		cover.GroupTransparency = if calm then gap else 0
		local screen = cover.AbsoluteSize
		local w, h = screen.X, screen.Y
		local side = math.max(w / 2, h)
		local shake = if shutAt and not calm then 0.016 * math.exp(-since * 9) * math.sin(since * 62) * h else 0
		local x = if calm then 0 else gap * (w / 2 + 0.17 * h)
		left.Size, right.Size = UDim2.fromOffset(side + 1, side), UDim2.fromOffset(side + 1, side)
		left.Position, right.Position = UDim2.new(0.5, 1 - x, 0.5, shake), UDim2.new(0.5, x - 1, 0.5, shake)
		leftShade.Visible, rightShade.Visible = gap > 0.002 and not calm, gap > 0.002 and not calm
		leftShade.Position, rightShade.Position = UDim2.new(0.5, -x, 0, 0), UDim2.new(0.5, x, 0, 0)

		-- cedule spadne na řetězech a při otevírání vyjede nahoru
		local k = math.clamp((since - 0.08) / 0.6, 0, 1)
		local down = if not shutAt then 0 elseif calm then 1 else 1 - math.exp(-6 * k) * math.cos(13 * k)
		if k <= 0 and not calm then
			down = 0
		end
		local up = if calm then 0 else math.clamp((open - 0.15) / 0.4, 0, 1)
		local signWidth = math.min(1.2 * side, 1.4 * w)
		sign.Visible = down > 0
		sign.Size = UDim2.fromOffset(signWidth, signWidth / 2)
		sign.Position = UDim2.new(0.5, 0, 0, math.min(0, h / 2 - side / 2) + (down - 1 - up * up * 1.25) * signWidth / 2 + shake)
		sign.Rotation = if calm then 0 else 1.4 * math.sin(now * 5) * math.exp(-since * 1.4)

		local lockSize = 0.45 * side
		lock.Visible = shutAt ~= nil and not (calm and gap > 0)
		lock.Size = UDim2.fromOffset(lockSize, lockSize)
		lock.Position = UDim2.new(0.5, 0, 0.5, 0.26 * side + shake + (3.4 * open * open - 0.25 * open) * h)
		lock.Rotation = open * 90

		local age = if open > UNLOCK then open - UNLOCK else since
		local life = math.clamp(age / 0.95, 0, 1)
		local ease = 1 - (1 - life) ^ 2
		for _, puff in dust do
			local shown = shutAt ~= nil and life < 1 and not calm
			puff.image.Visible = shown
			if shown then
				local size = puff.size * (0.7 + 1.7 * ease) * h
				puff.image.Size = UDim2.fromOffset(size, size)
				puff.image.Position = UDim2.new(0.5, (puff.x + puff.vx * ease * 0.6) * h, puff.y - 0.08 * ease, 0)
				puff.image.ImageTransparency = 0.45 + 0.55 * life
			end
		end
	end
	return self
end

return Vrata
