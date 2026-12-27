-- GAME LANGUAGE = ENGLISH: every text a player can see must be in English. See ServerScriptService.README_FOR_CLAUDE.
-- Časovač stavby (přání majitele): kolik času parta staví. Jen hlídá workspace.Site, nikdo ho nevolá.
-- Site.StartedAt = kdy kolo začalo, Site.FinishedAt = kdy byla stavba hotová (fáze Show). Čte CasStavbyClient.
local site = workspace:WaitForChild("Site")

local function update()
	local building = site:GetAttribute("Building")
	local phase = site:GetAttribute("Phase")
	if not building or phase == "Choose" then
		site:SetAttribute("StartedAt", nil)
		site:SetAttribute("FinishedAt", nil)
	elseif not site:GetAttribute("StartedAt") then
		site:SetAttribute("StartedAt", workspace:GetServerTimeNow())
		site:SetAttribute("FinishedAt", nil)
	end
	if site:GetAttribute("StartedAt") and phase == "Show" and not site:GetAttribute("FinishedAt") then
		site:SetAttribute("FinishedAt", workspace:GetServerTimeNow())
	end
end

local lastBuilding = site:GetAttribute("Building")
site:GetAttributeChangedSignal("Building"):Connect(function()
	-- nová stavba = nový čas, i kdyby se fáze Choose přeskočila
	if site:GetAttribute("Building") ~= lastBuilding then
		lastBuilding = site:GetAttribute("Building")
		site:SetAttribute("StartedAt", nil)
	end
	update()
end)
site:GetAttributeChangedSignal("Phase"):Connect(update)
update()
