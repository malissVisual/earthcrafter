-- Pusti zvuk vodopadu, jakmile se nacte (u kazdeho hrace zvlast). Hlasitost: ZvukVodopadu.Volume
local sound = script.Parent:WaitForChild("ZvukVodopadu")
while not sound.IsReady do
	task.wait(0.2)
end
sound:Play()
