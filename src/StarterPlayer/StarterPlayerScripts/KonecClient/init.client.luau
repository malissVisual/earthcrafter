-- GAME LANGUAGE = ENGLISH: every text a player can see must be in English. See ServerScriptService.README_FOR_CLAUDE.
-- Okno po dostavění: Back to Lobby odvede jen mě a hned, o Play Again se hlasuje. Rozhoduje KopaniServer.
local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")


local player = Players.LocalPlayer
local site = workspace:WaitForChild("Site")
local endVoteEvent = ReplicatedStorage:WaitForChild("EndVoteEvent")
local Oblet = require(script:WaitForChild("Oblet")) :: any
local Stavby = require(ReplicatedStorage:WaitForChild("Stavby")) :: any
local MenuData = require(ReplicatedStorage:WaitForChild("Menu"):WaitForChild("MenuData")) :: any
local toggleAction = ReplicatedStorage:WaitForChild("Inputs"):WaitForChild("PlayContext"):WaitForChild("Hlasovat")

local FONT = Font.new("rbxasset://fonts/families/BuilderSans.json", Enum.FontWeight.Bold)
-- Stejný styl jako HudClient: bílý text a tenké bílé linky, žádné barevné karty.
local WHITE = Color3.new(1, 1, 1)

local gui = Instance.new("ScreenGui")
gui.Name = "KonecHud"
gui.ResetOnSpawn = false
gui.DisplayOrder = 5
gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
gui.Parent = player:WaitForChild("PlayerGui")

local function style(instance: GuiObject, radius: number, thickness: number)
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, radius)
	corner.Parent = instance
	local stroke = Instance.new("UIStroke")
	stroke.Thickness = thickness
	stroke.Color = WHITE
	stroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	stroke.Parent = instance
end

local function text(parent: Instance, y: number, height: number, size: number, color: Color3): TextLabel
	local label = Instance.new("TextLabel")
	label.Position = UDim2.fromOffset(16, y)
	label.Size = UDim2.new(1, -32, 0, height)
	label.BackgroundTransparency = 1
	label.FontFace = FONT
	label.TextSize = size
	label.TextColor3 = color
	label.Parent = parent
	local shadow = Instance.new("UIStroke")
	shadow.Thickness, shadow.Color, shadow.Transparency = 1, Color3.new(0, 0, 0), 0.65
	shadow.Parent = label
	return label
end

local function button(parent: Instance, position: UDim2, size: UDim2, textSize: number): TextButton
	local new = Instance.new("TextButton")
	new.Position = position
	new.Size = size
	new.BackgroundColor3 = WHITE
	new.BackgroundTransparency = 0.92
	new.AutoButtonColor = false
	-- Pod myší se tlačítko jemně rozsvítí.
	new.MouseEnter:Connect(function()
		TweenService:Create(new, TweenInfo.new(0.15), { BackgroundTransparency = 0.75 }):Play()
	end)
	new.MouseLeave:Connect(function()
		TweenService:Create(new, TweenInfo.new(0.15), { BackgroundTransparency = 0.92 }):Play()
	end)
	new.FontFace = FONT
	new.TextSize = textSize
	new.TextColor3 = WHITE
	new.Parent = parent
	style(new, 14, 1.5)
	return new
end

-- Okno ve stylu menu: dřevěný rám a krémová deska, dole na obrazovce, aby za ním byla vidět stavba.
local HEAVY = Font.new("rbxasset://fonts/families/BuilderSans.json", Enum.FontWeight.ExtraBold)
local INK = Color3.fromRGB(52, 29, 17)
local Obrazky = require(ReplicatedStorage:WaitForChild("Menu"):WaitForChild("Obrazky")) :: any
local Zem = require(ReplicatedStorage.Menu:WaitForChild("Zem")) :: any -- společný vzhled oken a tlačítek

local function plate(parent: Instance, class: string, position: UDim2, size: UDim2, color: Color3, radius: number, border: number): any
	local new = Instance.new(class) :: any
	new.Position, new.Size, new.BackgroundColor3, new.BorderSizePixel = position, size, color, 0
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, radius)
	corner.Parent = new
	if border > 0 then
		local stroke = Instance.new("UIStroke")
		stroke.Thickness, stroke.Color, stroke.ApplyStrokeMode = border, INK, Enum.ApplyStrokeMode.Border
		stroke.Parent = new
	end
	new.Parent = parent
	return new
end
local function words(parent: Instance, position: UDim2, size: UDim2, color: Color3, value: string, outline: number, left: boolean?): TextLabel
	local label = Instance.new("TextLabel")
	label.Position, label.Size, label.BackgroundTransparency = position, size, 1
	label.FontFace, label.TextScaled, label.TextColor3, label.Text = HEAVY, true, color, value
	label.TextXAlignment = if left then Enum.TextXAlignment.Left else Enum.TextXAlignment.Center
	if outline > 0 then
		local stroke = Instance.new("UIStroke")
		stroke.Thickness, stroke.Color = outline, INK
		stroke.Parent = label
	end
	label.Parent = parent
	return label
end

local window = plate(gui, "Frame", UDim2.fromScale(0.5, 0.96), UDim2.fromOffset(660, 236), Color3.fromRGB(158, 92, 47), 20, 3)
window.Name = "Okno"
window.AnchorPoint = Vector2.new(0.5, 1)
window.Visible = false
Zem.earth(window, "stred")
local scale = Instance.new("UIScale")
scale.Parent = window
local heading = words(window, UDim2.fromOffset(24, 10), UDim2.new(1, -110, 0, 36), WHITE, "WHAT'S NEXT?", 3, true)
local closeButton = plate(window, "TextButton", UDim2.new(1, -54, 0, 9), UDim2.fromOffset(42, 38), Color3.fromRGB(214, 66, 58), 10, 3)
closeButton.FontFace, closeButton.TextSize, closeButton.TextColor3, closeButton.Text = HEAVY, 22, WHITE, "X"
closeButton.Modal = true -- uvolní myš zamčenou pohledem z první osoby
Zem.slab(closeButton)
local board = plate(window, "Frame", UDim2.fromOffset(14, 54), UDim2.new(1, -28, 1, -68), INK, 14, 0)
board.BackgroundTransparency = 0.55

local choices = {}
for index, id in { "again", "lobby" } do
	local new = plate(board, "TextButton", UDim2.new(if index == 1 then 0.25 else 0.75, if index == 1 then 4 else -4, 0, 62), UDim2.new(0.5, -28, 0, 92), if index == 1 then Color3.fromRGB(84, 168, 66) else Color3.fromRGB(164, 106, 62), 12, 3)
	new.Name, new.Text, new.AutoButtonColor, new.AnchorPoint = id, "", false, Vector2.new(0.5, 0.5)
	Zem.slab(new)
	local pop = Instance.new("UIScale")
	pop.Parent = new
	local function hover(on: boolean)
		TweenService:Create(pop, TweenInfo.new(0.16, if on then Enum.EasingStyle.Back else Enum.EasingStyle.Quad), { Scale = if on then 1.025 else 1 }):Play()
	end
	for _, event in { new.MouseEnter, new.SelectionGained } do
		event:Connect(function()
			hover(true)
		end)
	end
	for _, event in { new.MouseLeave, new.SelectionLost } do
		event:Connect(function()
			hover(false)
		end)
	end
	local picture = Instance.new("ImageLabel")
	picture.Position, picture.Size, picture.BackgroundTransparency = UDim2.fromOffset(12, 15), UDim2.fromOffset(62, 62), 1
	picture.ScaleType = Enum.ScaleType.Fit
	picture.Image = (if id == "again" then Obrazky.stavet else Obrazky.hotovo) or ""
	picture.Parent = new
	local title = words(new, UDim2.fromOffset(84, 14), UDim2.new(1, -96, 0, 32), WHITE, if id == "again" then "PLAY AGAIN" else "BACK TO LOBBY", 1, true)
	local info = words(new, UDim2.fromOffset(84, 52), UDim2.new(1, -96, 0, 21), WHITE, "", 0, true)
	choices[id] = { button = new, title = title, info = info, stroke = new:FindFirstChildOfClass("UIStroke") }
end
-- ubývající čas hlasování
local timeBar = plate(board, "Frame", UDim2.new(0, 18, 1, -32), UDim2.new(1, -36, 0, 20), INK, 10, 0)
local timeFill = plate(timeBar, "Frame", UDim2.new(), UDim2.fromScale(1, 1), Color3.fromRGB(255, 184, 64), 10, 0)
local timeText = words(timeBar, UDim2.fromOffset(0, 2), UDim2.new(1, 0, 1, -4), WHITE, "", 2)
timeText.ZIndex = 2
local longest = 1

-- Malé tlačítko, kterým se okno dá znovu otevřít.
-- Dřevěné a neprůhledné jako okno: krémová klávesa, nápis a zbývající čas.
local openButton = plate(gui, "TextButton", UDim2.new(0.5, 0, 1, -24), UDim2.fromOffset(270, 62), Color3.fromRGB(150, 96, 56), 16, 4)
openButton.Name, openButton.Text, openButton.AutoButtonColor = "Hlasovat", "", false
openButton.AnchorPoint = Vector2.new(0.5, 1)
openButton.Visible = false
Zem.slab(openButton)
local openPop = Instance.new("UIScale")
openPop.Parent = openButton
local function openHover(on: boolean)
	TweenService:Create(openPop, TweenInfo.new(0.16, if on then Enum.EasingStyle.Back else Enum.EasingStyle.Quad), { Scale = if on then 1.07 else 1 }):Play()
end
openButton.MouseEnter:Connect(function()
	openHover(true)
end)
openButton.MouseLeave:Connect(function()
	openHover(false)
end)
local openKey = plate(openButton, "Frame", UDim2.fromOffset(11, 11), UDim2.fromOffset(40, 40), Color3.fromRGB(250, 241, 220), 10, 2)
local openKeyText = words(openKey, UDim2.fromOffset(3, 6), UDim2.new(1, -6, 1, -12), INK, "V", 0)
words(openButton, UDim2.fromOffset(64, 8), UDim2.new(1, -78, 0, 28), WHITE, "WHAT'S NEXT?", 3, true)
local openTime = words(openButton, UDim2.fromOffset(64, 37), UDim2.new(1, -78, 0, 17), Color3.fromRGB(255, 214, 120), "", 2, true)

local myChoice: string? = nil
local canOpen = false

local isOpen = false
local flight: any = nil -- dron nad hotovou stavbou
local function endFlight(fast: boolean)
	if flight then
		flight.stop(fast)
		flight = nil
	end
end
local slide: Tween? = nil

-- Okno vyjede zdola a zase dolů odjede.
local function setOpen(open: boolean)
	open = open and canOpen
	if open == isOpen then
		return
	end
	isOpen = open
	closeButton.Modal = open -- při zavírání se myš hned vrátí do hry
	if slide then
		slide:Cancel()
	end
	if open then
		window.Position = UDim2.fromScale(0.5, 1.6)
		window.Visible = true
	end
	local info = if open then TweenInfo.new(0.35, Enum.EasingStyle.Back, Enum.EasingDirection.Out) else TweenInfo.new(0.2, Enum.EasingStyle.Quad, Enum.EasingDirection.In)
	local tween = TweenService:Create(window, info, { Position = UDim2.fromScale(0.5, if open then 0.96 else 1.6) })
	slide = tween
	tween.Completed:Connect(function(state)
		if state == Enum.PlaybackState.Completed and not isOpen then
			window.Visible = false
		end
	end)
	tween:Play()
	if UserInputService.PreferredInput == Enum.PreferredInput.Gamepad then
		GuiService.SelectedObject = if open then choices.again.button else nil
	end
end

for id, choice in choices do
	choice.button.Activated:Connect(function()
		local built = Stavby.LIST[site:GetAttribute("Building") or ""]
		-- Po tutoriálu vede obojí do lobby mezi ostatní hráče.
		local send = if built and built.tutorial then "lobby" else id
		myChoice = send
		endVoteEvent:FireServer(send)
		if send == "lobby" then
			canOpen = false
			setOpen(false)
			endFlight(true)
		end
	end)
end
closeButton.Activated:Connect(function()
	setOpen(false)
	endFlight(false) -- zpátky do postavy, může se porozhlédnout
end)
openButton.Activated:Connect(function()
	setOpen(true)
end)
toggleAction.Pressed:Connect(function()
	if isOpen then
		endFlight(false)
	end
	setOpen(not isOpen)
end)

-- Odchod uprostřed stavby: tlačítko pod úkolem (klávesa H) a okno, které se zeptá.
local leaveAction = ReplicatedStorage.Inputs:WaitForChild("MenuContext"):WaitForChild("Odejit")
local leaveButton = button(gui, UDim2.fromOffset(20, 98), UDim2.fromOffset(116, 36), 18)
leaveButton.Name = "Odejit"
leaveButton.BackgroundColor3, leaveButton.BackgroundTransparency = Color3.fromRGB(24, 17, 13), 0.35 -- čitelné i na světlé obloze
leaveButton.Visible = false
local leaveWindow = Instance.new("Frame")
leaveWindow.Name = "OknoOdejit"
leaveWindow.AnchorPoint = Vector2.new(0.5, 0.5)
leaveWindow.Size = UDim2.fromOffset(440, 200)
leaveWindow.BackgroundColor3, leaveWindow.BackgroundTransparency = Color3.fromRGB(104, 60, 33), 0
leaveWindow.Visible = false
leaveWindow.Parent = gui
style(leaveWindow, 18, 1.5)
local leaveScale = Instance.new("UIScale")
leaveScale.Parent = leaveWindow
text(leaveWindow, 16, 36, 30, WHITE).Text = "Leave this build?"
local leaveInfo = text(leaveWindow, 56, 46, 18, WHITE)
leaveInfo.TextWrapped = true
local stayButton = button(leaveWindow, UDim2.new(0, 20, 0, 118), UDim2.new(0.5, -28, 0, 60), 22)
stayButton.Text = "Keep building"
stayButton.Modal = true -- uvolní myš
local goButton = button(leaveWindow, UDim2.new(0.5, 8, 0, 118), UDim2.new(0.5, -28, 0, 60), 22)
goButton.Text = "Leave"

local function canLeave(): boolean
	local phase = site:GetAttribute("Phase")
	return (phase == "Dig" or phase == "Build" or phase == "Water") and not player:GetAttribute("VLobby") and not player:GetAttribute("NaZakladne")
end
local function setLeaving(open: boolean)
	open = open and canLeave()
	if open == leaveWindow.Visible then
		return
	end
	if open then
		local friends = false
		for _, other in Players:GetPlayers() do
			if other ~= player and not other:GetAttribute("VLobby") and not other:GetAttribute("NaZakladne") then
				friends = true
			end
		end
		leaveInfo.Text = if not friends then "This build will be cancelled. You keep your money."
			elseif site:GetAttribute("VlastniServer") then "Your friends keep building, but you can't come back to this build. You keep your money."
			else "Your friends keep building. You can come back from the lobby."
		leaveScale.Scale = math.min(1, gui.AbsoluteSize.X / 480, gui.AbsoluteSize.Y / 240)
		leaveWindow.Position = UDim2.fromScale(0.5, 0.56)
		TweenService:Create(leaveWindow, TweenInfo.new(0.2, Enum.EasingStyle.Quad), { Position = UDim2.fromScale(0.5, 0.5) }):Play()
	end
	leaveWindow.Visible = open
	player:SetAttribute("Odchazi", if open then true else nil) -- MenuClient zatím vypne kopání
	if UserInputService.PreferredInput == Enum.PreferredInput.Gamepad then
		GuiService.SelectedObject = if open then stayButton else nil
	end
end
leaveButton.Activated:Connect(function()
	setLeaving(true)
end)
leaveAction.Pressed:Connect(function()
	setLeaving(not leaveWindow.Visible)
end)
stayButton.Activated:Connect(function()
	setLeaving(false)
end)
goButton.Activated:Connect(function()
	endVoteEvent:FireServer("leave")
	setLeaving(false)
end)

-- Kdo toho v tomhle kole udělal nejvíc. leaderstats počítají od připojení, proto si pamatuju začátek kola.
local startStats: { [Player]: { [string]: number } } = {}
local function stat(who: Player, name: string): number
	local stats = who:FindFirstChild("leaderstats")
	local value = stats and stats:FindFirstChild(name)
	return if value and value:IsA("ValueBase") then (value :: any).Value else 0
end
-- Moje peníze a XP na začátku kola, ať je na konci vidět, co hráč vydělal.
local startMoney, startXp = 0, 0
local function xpNow(): number
	return MenuData.xpTotal(player:GetAttribute("Uroven") or 1, player:GetAttribute("XP") or 0)
end
local function markMoney()
	if site:GetAttribute("Phase") ~= "Show" then
		startMoney, startXp = stat(player, "Money"), xpNow()
	end
end
for _, name in { "StromStav", "MenuNacteno" } do -- uložené peníze a XP se můžou načíst až po začátku kola
	player:GetAttributeChangedSignal(name):Connect(markMoney)
end

local function dollars(value: number): string
	local digits = tostring(math.floor(value)):reverse():gsub("(%d%d%d)", "%1,"):reverse()
	return "$" .. (digits:gsub("^,", ""))
end
-- Na co hráč teď šetří: nejlevnější stavba, kterou ještě nemá.
local function nextBuild(): string
	local best: any = nil
	for _, id in Stavby.ORDER do
		if not Stavby.isUnlocked(player, id) and (not best or Stavby.LIST[id].price < best.price) then
			best = Stavby.LIST[id]
		end
	end
	if not best then
		return "WHAT'S NEXT?"
	end
	local money, name = stat(player, "Money"), string.upper(best.name)
	if (player:GetAttribute("Uroven") or 1) < best.level then
		return `NEXT: {name}  AT LEVEL {best.level}`
	end
	return if money >= best.price then `YOU CAN BUY: {name}` else `NEXT: {name}  {dollars(money)} / {dollars(best.price)}`
end

local function startRound()
	table.clear(startStats)
	markMoney()
	for _, who in Players:GetPlayers() do
		startStats[who] = { Dug = stat(who, "Dug"), Built = stat(who, "Built") }
	end
end
local function best(title: string, name: string): string?
	local winner, most = nil, 0
	for _, who in Players:GetPlayers() do
		local made = stat(who, name) - (if startStats[who] then startStats[who][name] else 0)
		if made > most then
			winner, most = who, made
		end
	end
	return if winner then `{title}: {winner.DisplayName} ({most})` else nil
end

local lastPhase: string? = nil
local showRound = 0
local function onPhase()
	showRound += 1
	local round = showRound
	canOpen, myChoice = false, nil
	setOpen(false)
	endFlight(true)
	local phase = site:GetAttribute("Phase")
	if lastPhase == nil or lastPhase == "Choose" or lastPhase == "Show" then
		startRound()
	end
	lastPhase = phase
	if phase == "Show" and not player:GetAttribute("VLobby") and not player:GetAttribute("NaZakladne") then
		task.wait(0.3)
		-- Poslední krok bývá zapálení ohně: dron počká, až se oheň rozhoří (OhenClient).
		local limit = os.clock() + 6
		while player:GetAttribute("Zapaluje") and os.clock() < limit do
			task.wait()
		end
		if round ~= showRound then
			return
		end
		local building = Stavby.LIST[site:GetAttribute("Building") or ""]
		local lines = { if building then string.upper(building.name) else "" }
		table.insert(lines, `+{dollars(math.max(0, stat(player, "Money") - startMoney))}   •   +{math.max(0, xpNow() - startXp)} XP   •   LEVEL {player:GetAttribute("Uroven") or 1}`)
		-- Nejlepší kopáč a stavitel dává smysl, jen když nás bylo víc.
		local crew = 0
		for who, from in startStats do
			if stat(who, "Dug") > from.Dug or stat(who, "Built") > from.Built then
				crew += 1
			end
		end
		local digger, builder = best("BEST DIGGER", "Dug"), best("BEST BUILDER", "Built")
		if crew > 1 and digger and builder then
			table.insert(lines, digger .. "   •   " .. builder)
		end
		local ok, made = pcall(Oblet.start, site, lines)
		if ok then
			flight = made
			repeat
				task.wait()
			until round ~= showRound or made.titleDone()
		else
			warn("Oblet:", made)
			task.wait(3)
		end
		if round == showRound and not player:GetAttribute("VLobby") then
			longest = 1
			canOpen = true
			setOpen(true)
		end
	end
end
site:GetAttributeChangedSignal("Phase"):Connect(onPhase)
task.spawn(onPhase)

while true do
	if canOpen then
			local endsAt = site:GetAttribute("EndsAt")
		local left = if endsAt then math.max(0, math.ceil(endsAt - workspace:GetServerTimeNow())) else 0
		longest = math.max(longest, left)
		local needed = site:GetAttribute("EndVotes_needed") or 1
		local waiting = if needed > 1 then `Vote ends in {left}s` else `Back to the lobby in {left}s`
		timeText.Text = waiting
		heading.Text = nextBuild()
		timeFill.Size = UDim2.fromScale(math.clamp(left / longest, 0.03, 1), 1)
		local votes = `{site:GetAttribute("EndVotes_again") or 0}/{needed} votes`
		-- Po tutoriálu se jde rovnou vybírat do lobby, tam stačí jedno tlačítko.
		local built = Stavby.LIST[site:GetAttribute("Building") or ""]
		local lesson = built ~= nil and built.tutorial == true
		choices.lobby.button.Visible = not lesson
		choices.again.title.Text = if lesson then "PICK A BUILD" else "PLAY AGAIN"
		choices.again.info.Text = if lesson then "In the lobby" elseif needed == 1 then "Pick your next build" elseif myChoice == "again" then `Voted!  {votes}` else `New build  {votes}`
		choices.lobby.info.Text = "Leave right now"
		choices.again.stroke.Thickness = 3
		choices.again.stroke.Enabled = myChoice == "again" -- obrys ukazuje, že hráč hlasoval
		choices.again.stroke.Color = if myChoice == "again" then Color3.fromRGB(255, 206, 84) else INK
		local input = UserInputService.PreferredInput
		openKeyText.Text = if input == Enum.PreferredInput.Touch then "!" elseif input == Enum.PreferredInput.Gamepad then "UP" else "V"
		openTime.Text = waiting
		scale.Scale = math.min(1, gui.AbsoluteSize.X / 700, gui.AbsoluteSize.Y / 420)
	end
	openButton.Visible = canOpen and not isOpen
	if leaveWindow.Visible and not canLeave() then
		setLeaving(false)
	end
	leaveButton.Visible = canLeave() and not leaveWindow.Visible
	-- Leave je pod úkolem, na mobilu až pod penězi.
	local menu, hud = player.PlayerGui:FindFirstChild("MenuHud"), player.PlayerGui:FindFirstChild("CistyHud")
	local below = menu and menu:GetAttribute("PodPenezi") or 10 + 78 * (hud and hud:GetAttribute("Meritko") or 1)
	leaveButton.Position = UDim2.fromOffset(18, below + 8)
	leaveButton.Text = if UserInputService.PreferredInput == Enum.PreferredInput.KeyboardAndMouse then "H  Leave" else "Leave"
	task.wait(0.1)
end
