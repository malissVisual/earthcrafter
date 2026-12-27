# claude3
Doing now: testing in game: pool water, torch lighting, repaired builds

## 2026-12-27 Plants no longer grow through poles
- Done: bushes, ferns and flowers on the ground move to the nearest free spot next to poles, walls and stones (24 builds). Piece counts are the same.
- Changed: StavbyPlany (freePlants), README_FOR_CLAUDE
- Studio: yes. Compared with the old version in Edit, not seen in Play.

## 2026-12-27 Tall grass to cut, where to dig
- Done: new step 2 "Cut the Tall Grass" with a scythe (3 to 12 s, no pay). Where to dig is only lightly marked: thin blue frame around the stairs, then a thin box around the whole area that still has dirt, with one "Dig here" label (no single block highlight). The old see-through stair shape is gone.
- Changed: KopaniServer, KopaniClient, HudClient, TutorialClient, TravaClient, BatohClient, Stavby (TOOLS.kosa), README_FOR_CLAUDE. New: Sekani, PorostClient, KopejTadyClient
- Studio: yes. Only in Studio: model ReplicatedStorage.Nastroje.kosa.
- Not tested in Play. In Edit only: scripts compile, grass can be cut to the end in all 30 builds.
- KopaniServer here already holds the round controls of the admin panel (KopaniApi.kolo, not my work); AdminServer and the newer Koliky are exported by their author.
- Watch out: during the grass Phase is already "Dig" but DigStage is "Grass" and there are no cells yet.

## 2026-12-27 Builds checked and repaired, water, torch, loading screen
- Done: builds are split into smaller pieces (more steps, same total pay). StavbyPlany.finish() closes gables up to the roof, fits poles, ends railings with posts, adds lintels over open doors. Pool water reaches the walls, tile seams closed, pouring is one stream. The player's character lights the fire (3 s busy). New loading screen (sky, grass, soil; text was brown on brown). Welcome flight and end replay rebuilt, trees no longer stand in front of the camera. Ladder goes on the pit wall, outlines have the shape of the piece.
- Changed: PrechodClient (init, Dron, Skladani, Placnuti), StavbyPlany, Stavby, Zakladna/Plany (massive_pool, tropical_resort, underground_house, waterfall_house), KopaniServer, KopaniClient, OhenClient (init, Postavicka), VodaClient, TravaClient, KonecClient/Oblet, Menu/Zem, MenuData, MenuClient, HudClient, README_FOR_CLAUDE
- Also exported as they are in Studio, not my work: Pokladani, Koliky, Klikani, Vylepseni, StromData, StromServer, StromClient, MenuServer, CasStavby*, VolbaClient, UpgradeMenuClient, TutorialClient, BatohClient, KrokyClient/Kameny
- Studio: yes. Only in Studio: ReplicatedStorage.TravaTrsy (grass tufts), Site.Ground parts changed from LeafyGrass to Grass.
- Not in the repo on purpose: ServerScriptService.Kody holds the player codes and this repo is public. KopaniServer was once saved over with an older copy: read the live source before every save.
- Tested in Play: bamboo_hut from start to end, welcome flight, end replay.
- Not tested / next: water and pouring, torch lighting by a real player, tiled pools, two players, phone, gamepad. Daily coins (+1100 in 7 days) are not in the economy simulation.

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
