# claude3
Doing now: nothing (UI, icons, menu, transitions, footsteps and fire lighting are usually mine)

## 2026-12-26 Skin shop (Robux)
- Done: skins for shovels, pickaxes and workers in 6 styles, plus 3 teaser styles (coming soon). SKIN SHOP opens only by clicking OPEN SHOP at the SHOP stall in the lobby. MY SKINS (button on the screen, key J) equips owned skins. Skins change only the look. Rules are in README_FOR_CLAUDE point 39.
- Changed: src/ReplicatedStorage/Skiny, Menu/SkinyStranka, Stavar/Oblek, src/ServerScriptService (SkinyServer, StavarServer, README_FOR_CLAUDE), SkinyClient, MenuClient, PrechodClient/Placnuti
- Only in Studio: ReplicatedStorage.Skiny.Ozdoby (35 ornament meshes) and SkinyAkce, InputAction Skiny in MenuContext. Sources of the ornaments are in skiny/ (skiny.py also needs stavar.py, which is not in the repo).
- MenuClient and README_FOR_CLAUDE were exported as they are in Studio, so they also hold newer changes made there by others.
- Studio: yes
- Not tested / next: a real purchase (the 18 game passes exist but are NOT on sale yet), phone, two players.
## 2026-12-26 High five played twice
- Done: one start = one high five, then LET'S BUILD! (StartAt stays set for about 2.5 s after the move, PrechodClient took it as a new start).
- Changed: src/ReplicatedFirst/PrechodClient (init, Placnuti)
- Studio: yes
- Not tested / next: with two real players.

## 2026-12-26 Transitions and fire lighting
- Done: metal gate deleted (owner's wish), short dark fade instead. High five of the crew rebuilt in the real lobby, it starts during the countdown. Drone flight only when the player really starts the game (PripojeniServer). The character of the player who lights the fire is animated too.
- Changed: src/ReplicatedFirst/PrechodClient (init, Placnuti)
- Already exported before: PripojeniServer, OhenClient, KrokyClient, README_FOR_CLAUDE points 19, 32, 33
- Studio: yes
- Not tested / next: high five and fire lighting with two real players, Back to Lobby between live servers.
