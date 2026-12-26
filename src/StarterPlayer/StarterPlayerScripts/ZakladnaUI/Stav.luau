-- GAME LANGUAGE = ENGLISH: every text a player can see must be in English. See ServerScriptService.README_FOR_CLAUDE.
-- Společný stav UI základny: kdo jsem, můj pozemek, stavby a jejich rozpracovaná fáze. Jen čte, píše server.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")

local Stav = {}
Stav.player = Players.LocalPlayer -- zkouška v editoru sem dá náhradu
Stav.zakladna = ReplicatedStorage:WaitForChild("Zakladna")
Stav.guiParent = nil :: Instance? -- nil = PlayerGui
Stav.zkusebniVstup = nil :: string?

-- Moduly základny až při prvním použití. Pravidla dělá server, dokud chybí, vrací se nil.
local loaded: { [string]: any } = {}
function Stav.modul(name: string): any
	if loaded[name] == nil then
		local script = Stav.zakladna:WaitForChild(name, 5)
		local ok, result = pcall(require, script)
		if not ok then
			warn("[Zakladna] modul " .. name .. " nejde načíst")
			return nil
		end
		loaded[name] = result
	end
	return loaded[name]
end

function Stav.posli(action: string, ...)
	Stav.zakladna.BaseEvent:FireServer(action, ...)
end

function Stav.vstup(): string
	if Stav.zkusebniVstup then
		return Stav.zkusebniVstup
	end
	local input = UserInputService.PreferredInput
	return if input == Enum.PreferredInput.Touch then "touch" elseif input == Enum.PreferredInput.Gamepad then "gamepad" else "keys"
end
function Stav.priZmeneVstupu(callback: () -> ())
	UserInputService:GetPropertyChangedSignal("PreferredInput"):Connect(callback)
end

function Stav.vrstva(name: string, order: number): any
	local gui = Instance.new(if Stav.guiParent then "Frame" else "ScreenGui") :: any
	gui.Name = name
	if Stav.guiParent then
		gui.Size, gui.BackgroundTransparency, gui.ZIndex = UDim2.fromScale(1, 1), 1, order
	else
		gui.ResetOnSpawn = false
		gui.DisplayOrder = order
		gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	end
	gui.Parent = Stav.guiParent or Stav.player:WaitForChild("PlayerGui")
	return gui
end

function Stav.penize(): number
	local stats = Stav.player:FindFirstChild("leaderstats")
	local value = stats and stats:FindFirstChild("Money")
	return if value then value.Value else 0
end
function Stav.body(): number
	return Stav.player:GetAttribute("Body") or 0
end
function Stav.uroven(): number
	return Stav.player:GetAttribute("Uroven_zakladny") or Stav.modul("Katalog").tierFor(Stav.body())
end

-- Pozemky a stavby -------------------------------------------------------------------
function Stav.pozemky(): { Instance }
	local island = workspace:FindFirstChild("Ostrov")
	local list = {}
	for index = 1, 4 do
		local plot = island and island:FindFirstChild("Pozemek" .. index)
		if plot then
			table.insert(list, plot)
		end
	end
	return list
end
function Stav.pozemek(): any
	local index = Stav.player:GetAttribute("Pozemek")
	local island = workspace:FindFirstChild("Ostrov")
	local plot = index and island and island:FindFirstChild("Pozemek" .. index)
	return if plot and plot:FindFirstChild("Zem") then plot else nil
end
function Stav.vsechnyStavby(): { Model }
	local list = {}
	for _, plot in Stav.pozemky() do
		local folder = plot:FindFirstChild("Stavby")
		for _, model in if folder then folder:GetChildren() else {} do
			if Stav.plan(model) and model:GetAttribute("Frame") then
				table.insert(list, model)
			end
		end
	end
	return list
end
function Stav.moje(model: Instance): boolean
	return model:GetAttribute("Majitel") == Stav.player.UserId
end
function Stav.najdi(uid: string): Model?
	for _, plot in Stav.pozemky() do
		local folder = plot:FindFirstChild("Stavby")
		local model = folder and folder:FindFirstChild(uid)
		if model then
			return model
		end
	end
	return nil
end
function Stav.plan(model: Instance): any
	return Stav.modul("Katalog").LIST[model:GetAttribute("Plan") or ""]
end

-- Na čem se zrovna pracuje: číslo fáze a její zadání, nil = stavba je hotová a nic se nepřidává.
function Stav.faze(model: Instance): (number?, any)
	local index, stage = Stav.modul("Pravidla").active(model, Stav.plan(model))
	if stage then
		return index, stage
	end
	return nil, nil
end
-- Kolik čeho ještě chybí dodat a jaká část fáze je hotová.
function Stav.zbyva(model: Instance, need: { [string]: number }): ({ [string]: number }, number)
	local rest, done, total = {}, 0, 0
	for id, count in need do
		local used = math.min(count, model:GetAttribute("H_" .. id) or 0)
		rest[id] = count - used
		done += used
		total += count
	end
	return rest, if total > 0 then done / total else 0
end
function Stav.mam(id: string): number
	return Stav.player:GetAttribute("Sur_" .. id) or 0
end

-- Co už hráč jednou dělal (stejný seznam jako NapovedaClient).
local learned: { [string]: boolean } = {}
function Stav.umi(id: string): boolean
	return learned[id] == true or table.find((Stav.player:GetAttribute("Umi") or ""):split(","), id) ~= nil
end
function Stav.nauc(id: string)
	if not Stav.umi(id) then
		learned[id] = true
		local event = ReplicatedStorage:FindFirstChild("LearnEvent")
		if event and not Stav.guiParent then
			event:FireServer(id)
		end
	end
end

return Stav
