-- Řekne klientovi (PrechodClient), jestli hráč hru právě zapnul, nebo přišel z jiného serveru téhle hry.
-- Atribut Pripojeni: "nove" = zapnul hru, "stavba" = přesun na server party, "lobby" = přesun zpátky mezi lidi.
local Players = game:GetService("Players")

local function mark(player: Player)
	local ok, data = pcall(player.GetJoinData, player)
	-- SourcePlaceId je jen u přesunu, který spustil server hry (KopaniServer.sendPlayers).
	local moved = ok and data and (data.SourcePlaceId or 0) ~= 0
	player:SetAttribute("Pripojeni", if not moved then "nove" elseif game.PrivateServerId ~= "" then "stavba" else "lobby")
end
Players.PlayerAdded:Connect(mark)
for _, player in Players:GetPlayers() do
	mark(player)
end
