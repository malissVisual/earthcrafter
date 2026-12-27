--[[
	NOTE FOR EVERY CLAUDE WORKING IN THIS PLACE

	1. The game is in ENGLISH. Every text a player can see (UI, prompts, signs, item and
	   building names, messages) must be written in English. The team itself speaks Czech,
	   so keep talking to them in Czech.

	2. Everything visible was translated on 2026-12-26: Stavby, Vylepseni, MenuData,
	   KopaniServer, KopaniClient, IkonkyClient, MenuServer, MenuClient, and the lobby signs.
	   If you still hold an older copy of one of these scripts, read the live one again before
	   you edit it, so you do not bring the Czech texts back.

	3. leaderstats were renamed: "Peníze" -> "Money", "Vykopáno" -> "Dug", "Postaveno" -> "Built".

	4. Internal ids did NOT change (bazen, prkna, lopata, kolecko, Up_lopata, Nast_velikost,
	   Obchod, instance names, data store keys). Please do not rename them: scripts and saved
	   data depend on them.

	5. Several people edit this place live. Read the current source right before each edit and
	   change only your own part.
	6. (OLD, replaced by point 31) Workspace.Mistnost (start CIRCLE in the lobby; stepping in opens the photo popup from VyberClient, votes count only inside; the old board and room are in ServerStorage.KopaniZaloha),
	   Workspace.Stroj (Dirt Machine), ReplicatedStorage.Nastroje (tool
	   models), scripts KonecClient (end vote) and BatohClient (dirt bag). Dirt goes to
	   the bag (player attribute "Dirt") and is emptied at the machine. Money: see 38.
	   Rocks need the pickaxe (switches by itself). Stairs are carved first ("DigStage").
	7. Workspace.PracovniStoly = workbenches. Planks, Wood and Stone come raw ("raw_<id>" in Stavby.MATERIALS),
	   are put on a bench and worked with the right tool. The tool comes to the hand
	   by itself, see 10.
	37. Owner's wish: EVERYTHING IN THE WORLD IS DONE WITH A CLICK, no E key and no ProximityPrompt. The server registers a thing with Klikani.add
	   (tag "Klik", attributes Klik = kind, KlikDosah, KlikStred, KlikVelikost). KopaniClient (findUse, offer) finds what the crosshair points at, writes what the click
	   does and fires UseEvent(part, what). Right-click puts the carried material ON THE GROUND (Site.Odlozeno, table Zem in KopaniServer): it stays there and anybody
	   can pick it up. It goes back to the pile only when it is put down right next to it. KopaniServer is close to the limit of 200 local variables, use tables or modules.
	38. Owner's wish: MONEY COMES IN SMALL BITS FOR EVERY PIECE OF WORK: each dig (DIG_SHARE of the dirt price at once, only the rest at the machine), each placed
	   part, each workbench hit, each bucket (pay in KopaniServer, numbers in Vylepseni). MinceClient shows "+$" at the crosshair with a quiet coin sound.
	8. After a build: Back to Lobby = instant, only for that player. Play Again = vote, then a NEW build is picked.

	9. The build site is an island now: Terrain (sea level y = -4), Workspace.OstrovDekorace, StavenisteDekorace, Les.
	   Site.Ground parts were cut to the area under the fence.
	10. Owner's wish: everybody owns all tools from the start and the right one is equipped automatically (pickTool in
	   KopaniClient, by what the player aims at; attribute Tool, RemoteEvent ToolEvent: id = take it, "" = put the tool away,
	   nil = put the material on the ground, right-click). There is no tool rack and no inventory column any more.
	   Material bulk, placeTool and the clay/turf animations: see Stavby, KopaniClient and BatohClient.
	11. The bag is just a bag (attribute Dirt): it fills up and must be emptied at the Dirt Machine. Ores exist only as
	   prettier, more valuable rocks (ReplicatedStorage.Mineraly). They are NOT counted or shown to the player.
	   The bag is not visible on the character (owner's wish), only the bar shows it.
	12. Placing: one click = the one part the player looks at (aimGhost in KopaniClient helps when the crosshair is just next to a thin outline, owner's wish). HOLDING the button after the first part places every outline the player sweeps the
	   crosshair over, never anything else (owner's wish: no autopilot, holding in KopaniClient). Piles hold the exact amount
	   needed; what is carried or lies on the ground is missing from the pile. Pools are filled by players with the
	   bucket from the well (Workspace.Studna, attribute Voda, VodaClient).
	13. Owner's wish: Keep white guidance text with a soft stroke and smooth fades. The task card and the goal marker are the exceptions:
	   the marker is a dark sign with a gold edge and a big gold arrow (owner's wish, it was hard to see). No marker and no hint in the lobby (owner's wish). The task card:
	   Its dark earth plate shows the percentage beside the step above a slim bar. The hint wraps between controls or moves above them on narrow desktop windows. HudClient draws
	   the task, one instruction "what to do now", the held thing and the white arrow to the next goal. IkonkyClient, NapovedaClient
	   and InventarClient are replaced and disabled. New on-screen text should use the same style.
	   The view (hands, run bob, landing, FOV kick) is in KopaniClient (moveView); MenuClient only publishes the attribute Fov.
	14. Models from Blender: ReplicatedStorage.Kousky (material pieces), StavenisteDekorace.Rekvizity (fence, gate, benches...).
	   Old parts with the attribute JenKolize are invisible on purpose, they are the collision. Backups: ServerStorage.KopaniZaloha.
	19. Owner's wish: ALL buildings are in the normal rounds and are picked in the circle (30 builds, 1 to 5 stars = def.stars). The 27 big ones come from
	   Loading screen: sky with the game name, grass and soil below (picture zem_okno), text and bar on the soil with a dark outline.
	   In the middle a crossed hammer and saw that gently pulse (picture 120290247617456). It stays at least 5 seconds when the game starts (owner's team wish, JOIN_MIN) and 3 seconds after a move between servers (MOVE_MIN).
	   Meanwhile the lobby assets are preloaded and the drone already waits at the start of its path behind the screen (Dron.play, open), so shadows do not pop in. A crew sees the site first, not the lobby. Never put a UIGradient on the CanvasGroup itself, it tints the text too (brown on brown).
	   ReplicatedStorage.StavbyPlany (def.plan = true): it turns the plans in Zakladna.Plany into round pieces (a "Kus" = invisible box with the kit model
	   inside). The pit is 11 deep now, they have no carved stairs (step "Carve the Stairs" is skipped, a ladder stands in the pit instead), and
	   height does not count for the building reach. New materials: bambus, rostliny, vybava. The old Baseplate was split into 4 parts around the pit.
	   Photos on the cards: VyberClient. The MY BASE button and its key are hidden, do not bring them back.
	   Owner's wish: builds are UNLOCKED WITH MONEY. Prices are in Stavby (PRICES, 0 = free, the first three are free). Bought in the picker (VyberClient -> RoomEvent
	   "buy" -> StromServer), kept in the player attribute "Stavby" and saved in Strom_v1 together with the money. Only the host needs to own the build.
	20. The WHEELBARROW WAS REMOVED (owner's wish), do not bring it back. Its model, lobby stand and client script lie in ServerStorage.OdlozenoZeHry.
	   Dig marks are thin white outlines only, no yellow and no visible ores.
	15. The jungle base (MY BASE), ask the owner before editing. ReplicatedStorage.Zakladna (kit Dily, plans in Plany), Workspace.Ostrov,
	   scripts Zakladna* on server and client. Players there have the attribute NaZakladne = true, and the round game must
	   leave them alone (use inRound() in KopaniServer instead of Players:GetPlayers()).
	16. Upgrade tree (key B): 62 upgrades. Only useful things a player feels while working, no special powers (dynamite, drones, magnets... were
	   removed, the owner does not want them). StromData (nodes, prices), StromServer (buying; saves money, nodes and hints
	   in "Strom_v1"), StromClient, SilyServer / SilyClient (only the FINISH BONUS). Node ids are saved, do not rename them.
	   Icons come from ReplicatedStorage.Ikony (our own Blender icons), no emoji or store images.
	17. Menu icons (MenuHud) show during the round too: all of them on the right edge (in the lobby too), on touch in a row at the top right. Keep that
	   space free. Money, XP and the bag use the same dark earth plate as the task. XP gains appear below XP on touch and above XP on desktop. Holding Left Ctrl frees the mouse during the round (no hint on screen, owner's wish). XP and levels: MenuData + MenuServer (attributes Uroven, XP).
	18. Owner's wish: EVERYTHING in the tree is paid with level points (1 per level, node.price), not coins. StromServer publishes them as
	   the attribute Pointy; they are not saved, they are counted from the level + points won in the spin (attribute BodyNavic, saved by MenuServer). Nodes bought earlier for coins are in data.free and cost
	   no points. Fifth branch BAG. Nodes unlock at levels 1 to 50 (level of each node in StromData). All of them cost 75 points, a level 50 player has 50, so everybody has to choose.
	   INVISIBLE BUFFS (owner's wish: no object, no button, you just feel it): module ServerScriptService.Buffy decides, writes the player attributes Buff*,
	   Vylepseni turns them into speeds for server and client, BuffyClient shows the tiny white text. Positions in the tree: run overlap_check.js after a change.
	   Owner's wish: UPGRADES ARE A GRIND and the start is hard. Every node also needs a finished JOB of its branch (StromData.WORK: dig blocks, carry steps, place pieces,
	   earn money, empty dirt). Buffy counts the work, StromServer saves it (data.prace, attributes Prace_<branch>), a bought node uses its work up. No free point,
	   small starting stats (STATS base), slow first levels (FIRST_LEVELS), first pits are 3 deep. The first nodes are strong, so the player feels each one.
	   LOOK of the tree (owner's wish: a big real tree, nothing childish): a Blender render of a night forest and a cut through the soil. BUILD, CARRY, MONEY are branches,
	   DIG, BAG are roots, START is at the foot of the trunk. Bought branches glow, leaves (or mushrooms at the roots) grow with every upgrade. Plates and the card are dark and plain.
	   The picture follows StromData.POSITION and StromData.curve: after a change run docs/tree-check/overlap_check.js strom/strom.json, blender/strom.py, blender/strom_dily.py and upload it again.
	   To test as a new player in Studio: ServerStorage attribute NovyHrac = your UserId. Nothing is loaded or saved then, delete the attribute to get your progress back. The SHOP icon is now UPGRADE TREE.
	   GEAR page is gone (owner's wish), shovels come only from levels (not from the spin) and equip themselves. The XP bar and the bag bar are THICK on purpose,
	   the owner did not like the thin lines.
	   The bag bar sits bottom right above the held tool. The task card shows only the percent, no "Left: Dirt / Rocks" (owner's wish).
	19. ReplicatedFirst.PrechodClient = transitions. The drone flight (module Dron) plays ONLY when the player starts the game, not after a move between servers
	   (attribute Pripojeni from PripojeniServer: nove / stavba / lobby, owner's wish). Round start with 2+ players: worker high five on the lobby platform (Placnuti, real world
	   and camera, client only), it ends about when the round starts. Every other long teleport: a short dark fade. The metal gate was deleted (owner's wish), do not bring it back.
	   It only watches Site.Phase/EndsAt and character jumps, no other script has to call it.
	   The welcome (Dron): ONE smooth take without cuts (PATH): a finished build (PICKS) on the lobby meadow, workers notice the drone and wave, the camera circles it and lands behind the
	   player. Owner's wish: nothing artificial, so no falling pieces, no racing sun and no fireworks here. Client only (folder DronStavba), removed after the shot.
	   Skladani = pieces falling into place, used only by Oblet.
	   End of a build (Phase Show): KonecClient.Oblet flies a drone around Site.Building, replays the whole build with local copies (the real one is only hidden), then BUILD COMPLETE!, then KonecClient opens the WHAT'S NEXT? window (earth look, point 40).
	   No mouse sensitivity and no FOV in SETTINGS (owner's wish): sensitivity is Roblox's own, FOV is fixed in MenuData.FOV.
	20. StavarServer (+ module Oblek) dresses the player's own avatar as a worker on the build site: own head, face and skin colour stay
	   (owner's wish, OWN_HEAD in Oblek), hair and hats hide under the helmet. 6 helmet/vest colours, everyone another one. The own look comes back in the lobby and on the base. Blender meshes are in
	   ReplicatedStorage.Stavar.Kusy (source Documents/RobloxIkonky/stavar.py), welded to the avatar parts as the model "Stavar".
	   Shirt colour = SLEEVE in KopaniClient, change both together.
	21. Sprint = Left Shift (gamepad L3), BehClient: multiplies the WalkSpeed set by the server and widens the view a bit. How fast the player
	   sprints with each material is in BehClient (WEIGHT). On the base BehClient also sets the field of view.
	22. Digging works in eighths: a 1x1x1 cell has an 8-bit mask (bits in KopaniServer, nil = whole) and is drawn with 1 to 4 boxes, parts[key] is a LIST.
	   The mark is a very light tint plus a soft light that glides with the aim (markCells in KopaniClient). Owner's wish: visible, but gentle.
	23. Ladders never appear on their own. Players take one from Workspace.StojanZebriku (carried as the material "zebrik"), look at the edge
	   of the pit and click. Stavby.ladderSpot finds the place for both server and client, Stavby.ladderFrame leans it right on the real wall (rays), the server moves it when the wall moves, Site.Zebriky holds the standing ones. The old notice
	   board is in ServerStorage.OdlozenoZeHry.
	24. Outlines (Site.Ghosts) are visible ONLY for the material the player holds (tintGhosts in KopaniClient), the arrow leads to the nearest one.
	   An outline has the SHAPE of the real piece, not a box (owner's wish): Pristi.shape in KopaniServer puts tinted copies of the model into the outline. The box itself
	   is invisible and only catches the aim, the clickable area is a bit bigger than what is drawn (aimGhost). A part with the attribute Obrys shows only that child (palm trunk).
	25. The pile in the hands shows the REAL number of pieces (Kousky.pile lays them out: hands, workbench and ground). In the Build phase pale gold dots on the
	   ground lead to the goal (HudClient: goal.walk, moveDots) and the target glows gold (goal.cell). Owner's wish: guide gently, do not cover the view.
	26. Furniture and fires are ASSEMBLED by the players, nothing big comes ready made (owner's wish). RECIPES in StavbyPlany split a kit item into steps
	   (bed = planks frame, then fabric), piece.waits = the part that has to stand first. Campfires are stones + logs (layCampfire). All flames wait for the
	   last stage and are lit with the material "pochoden" (Torch). Piles show the real number of pieces.
	   Big things take MANY pieces, one plank must not make half a house (owner's wish): floors go board by board, bamboo walls in bundles, the water wheel is hub, spokes,
	   rims and paddles, stone walls go stone by stone, stairs step by step, big boulders are heaps, the rest is cut by GRID (layParts, layWheel in StavbyPlany; Stavby.smaller for the 3 old builds).
	   A stage with many posts and beams gets its own step "... Frame" first (FRAME, COVER).
	   StavbyPlany.finish() tidies every plan: walls and gables are filled up to the roof, poles are cut or stretched to it, railing ends get a post, railings on stairs have upright posts, left roof corners get rows of thatch. Do not leave gaps to be "fixed by eye" in the plans; `more` in DATA = pieces added in a plan that must not raise the pay.
	   Pool water: Roblox draws water in 4x4x4 cells and a partly filled cell shrinks, so fillWater / pourLevel in KopaniServer fill whole cells, also behind the walls and under the floor. Do not cut it to the exact rectangle, the water would stop short of the walls.
	   `waters` in StavbyPlany = the exact inside of the pool { x0, z0, x1, z1, bottom, level }, the overlap is added only while filling. Plany.build moves wall pool_tile 0.1 inwards and makes pool_edge 0.15 wider, do not repeat that in the plans.
	   Pouring is drawn by `pour` in VodaClient: one stream and rings made of Beams, it ends on the real water surface or on the floor. The pay and XP for a whole build stay the same: attribute Podil on a piece = its share, read by putPiece.
	   Building materials have bulk 2 or 3 (Stavby), so the player carries more of the small pieces.
	27. The building plot never changes its surface (owner's wish): it is a MEADOW from the start to the end, no sand, no covers. Untouched top cells look exactly like the plot around (SURFACE).
	   After the stakes the pit is outlined by white lines on the ground (drawLines, follows depthAt) and the stakes sink away.
	28. LAYOUT of the site: everything the players use is on the WEST / south-west side (machine and well in the north-west corner, piles, wood, workbenches,
	   ladders, crates). The east side stays empty for building. The decorative campfire is in ServerStorage.OdlozenoZeHry.OhnisteUStolu, do not bring it back.
	29. A player can leave a running build: button / key H (KonecClient) -> EndVoteEvent "leave" -> attribute VLobby. The others keep building, the player
	   comes back through the lobby circle. When nobody stays, the main loop cancels playRound and a new choice starts. Use atSite() for the players who are
	   really building, inRound() also counts those who left.
	30. The site is a forest clearing (owner's wish: it must blend with nature, no prepared rectangle): Terrain grass and trampled earth around the pit,
	   Grass parts only in and right next to the pit (owner's wish: no LeafyGrass, its dead leaves looked like moss). TravaClient puts low grass tufts and a few flowers on the untouched
	   meadow (client only, templates ReplicatedStorage.TravaTrsy), they vanish where somebody digs or builds. No roof over the workbenches, no plank floor, no fence around, no stone ring. No BUILD SITE gate on the site either (the owner did not like it). The well stands aside at
	   (-15, -9.5). Old things are in ServerStorage.OdlozenoZeHry.StavenistePlac (also the old terrain as a TerrainRegion).
	31. VyberClient shows one card in portrait or two in landscape. The window is a cut through the earth (point 40).
	   The selected build is the light card with a gold button, the others are brown. Gold also marks the difficulty of the first visible card. Green confirms the room.
	   On narrow portrait screens the crew actions move below the photo and title. VyberOtevren hides the side icons and money during selection.
	   MenuClient reserves space for the task on touch devices. Keep its task scale in sync with HudClient.
	   LOBBY ROOMS: Workspace.Mistnosti.Pole1..5 (5 circles in one row right behind the lobby gate, z = -25; seen from the spawn: gate + circles ahead, SHOP 90 degrees left, The Pickaxe 90 degrees right (owner's wish 2026-12-27). If the SHOP building moves, change SHOP_STALL in Menu.SkinyStranka. 1.4x bigger since 2026-12-27, owner's wish: side by side, more than 6 people must fit; the look stays. Who stands inside = Podlaha.Size.X). First player on a circle = host, picks the build and the number of players (VyberClient),
	   CREATE ROOM, then START at once or wait for friends (a full room starts itself). KopaniServer ("Políčka v lobby") owns the state, RoomEvent sends
	   create / edit / start / join. Circle attributes: Stav, Host, HostName, Build, Max, Count, Names. Player attributes: Pole, VPoli, StartAt, Parta.
	   VLobby = true for EVERYBODY who is not building now (also new players). In the live game EVERY crew, also the first one and
	   also a single player, goes from the public lobby straight to its own reserved server, nobody builds in the public server (owner's wish 2026-12-27; sendCrew, onArrival).
	   Building on the spot (launchRoom) happens only on a crew server (Site attribute VlastniServer) and as a fallback when the teleport failed twice (room.here).
	   Studio does the same since 2026-12-27 (Roblox opens a new test server, the playtest goes on there). PrivateServerId says nothing in Studio, so a crew server is recognized by the TeleportData in onArrival.
	   Only a player whose progress is not saved in Studio (StromStav offline, e.g. NovyHrac) builds on the spot, the move would wipe the test progress. Voting (VoteEvent, Votes_*) is gone.
	32. OhenClient = lighting a fire (owner's wish): the PLAYER does it. For 3 seconds they hold the torch in the hand, turn and reach to the fire, it smoulders, flares up and then crackles. It reacts to a "Kus" with Druh == "pochoden" in Site.Building; the attribute Kdo (UserId, set in KopaniServer.putPiece) says whose character does it.
	   Other players see the same motion (module OhenClient.Postavicka, joints posed in code, no animation assets). Out of arm's reach a spark flies from the torch. While the local attribute DrziPochoden is set, the player cannot move or do anything (OhenClient.takeHands, KopaniClient); it always ends by itself. While any fire burns up, the local attribute Zapaluje is set and KonecClient waits with the drone.
	   The old DONE text in HudClient is switched off, the end of a build is shown by KonecClient (window + button "V WHAT'S NEXT?").
	33. KrokyClient = footstep sounds by surface (grass, stone, sand, dirt, wood), the default Roblox running sound is muted. The table SURFACE maps materials.
	   The lobby path stones are one big mesh that rays cannot hit, KrokyClient.Kameny is a map of them: remake it when the paths in Lobby.Priroda.cesty change.
	34. TUTORIAL = the Campfire (owner's wish). Stavby.LIST.campfire.tutorial = true: it is not in Stavby.ORDER, cannot be bought and is open only until the
	   tutorial is done ("tutorial" in the attribute Umi, saved by StromServer; Stavby.tutorialDone). TutorialClient asks a new player (start or skip), TutorialServer
	   puts them on a free circle, then the client creates a normal room for 1, so KopaniServer knows nothing about it. TutorialStart (local attribute) keeps VyberClient quiet.
	   The lesson card is at the top, HudClient still tells what to do now. In the tutorial HudClient sends the player to sell the dirt after digging.
	35. LUCKY SPIN is switched off for now (owner's wish): MenuData.SPIN_ON = false. Daily and level rewards give no spins. The game is called EarthCrafter.
	39. Skin shop (Robux, by Claude 3): ReplicatedStorage.Skiny = colours, prices, game pass ids (PASSES) and dress(); Menu.SkinyStranka = two pages: SKIN SHOP (opens only by clicking OPEN SHOP at the SHOP stall in the lobby, owner's wish) and MY SKINS (button on the screen, key J, equips owned skins); Skiny.SOON = teaser skins marked COMING SOON; SkinyServer = ownership, equipping, saving (Skiny_v1); SkinyClient = first person view. Skins only change looks. The 18 passes exist but are off sale: the shop shows COMING SOON until the sale is switched on. Worker skins go through Oblek.wear(character, index, skin).
	36. ECONOMY (owner's wish): every build has a price AND a level (ECONOMY in Stavby, checked by StromServer, shown by VyberClient). Money is tight on purpose:
	   work + finish reward (SilyServer, full to everybody who worked) + level cash is just enough for the next build when playing alone, crews have more money but are
	   held by the level. Nobody has to repeat a build. XP for work is shared by the crew (MenuServer), XP for finishing goes by stars. The numbers were simulated:
	   when you change PRICES, XP or the pay for work, count them again.
	37. BUILT stamp (owner's wish): a build the player has already finished has a green stamp on its card in VyberClient ("BUILT", "BUILT x3"). SilyServer reports it
	   for everybody who worked (KopaniApi.finished), StromServer counts and saves it (data.hotovo, attribute Hotovo = "id:count,..."). Counted since 2026-12-27.
	40. ONE LOOK FOR THE UI (owner's wish): windows are a cut through the earth with grass on top, buttons and cards are stone slabs. Everything goes through
	   ReplicatedStorage.Menu.Zem: Zem.earth(frame, kind) = background of a window or bar, Zem.slab(item) = button or card. Do not add new frames, gradients or wood by hand.
	   Only the icons on the right edge are wooden planks, Zem.wood(item) (owner's wish, the grey stone looked ugly there).
	   Change the colour of a slab only through BackgroundColor3. Zem.slab draws the text of a button in the child Napis, keep writing to the button's own Text.
	   Colours: green = confirm, gold = money and selection, red = close, brown = select, grey = locked. The grass sticks out above the frame, leave about 34 px there.
	   The pictures are made by blender/ui_zem.py (folder ui/). The upgrade tree keeps its own dark plates, only its coloured buttons are stone.
	41. CODES (owner's wish, 2026-12-27): menu page Kody in MenuClient (key M). The icon on the right edge shows only in the lobby, during a round the page is a tab in the menu window.
	   Codes and rewards are ONLY in ServerScriptService.Kody (never move them to ReplicatedStorage, players could read them). MenuServer actions.code gives the reward, each player
	   once per code, saved in Menu_v1 as data.codes. Levels from a code are normal levels with their normal reward. Several levels at once show ONE level up banner with the sum.
42. PREPARE AHEAD (owner's wish 2026-12-27: nobody waits while a friend finishes a step): while stage N is built, the workbench materials of stage N+1 can already be taken,
   worked and laid down (KopaniServer table Pristi: Pristi.soon = countActive + next-stage need, used by pileFree, clearBenches, the Carry resets). N+1 pieces still cannot be
   placed. Very faint N+1 outlines are in Site.GhostsNext (not Site.Ghosts, arrows ignore them). Site attribute Pristi and pile attribute Pristi make HudClient say "Prepare ... for the next step".
43. UPGRADE RANKS (owner's wish 2026-12-27: start weak, upgrade often, choose more; this REPLACES the grind of point 18). Base stats are low (StromData.STATS: hands 3, bag 80...).
   Every node except START, the size-3 tips and Rock Crusher has up to 3 ranks (node.maxRank, node.rankEffects); buying an owned node buys its next rank, 1 point each,
   rank N needs node.level + (N-1)*RANK_LEVELS. Ranks 2+ are in the player attribute "StromRanky" ("dig_t1:2,...") and data.ranky; "Strom" stays the rank>=1 bitmask.
   Points = START_POINTS (0 since 2026-12-27: NO upgrading right at the start, the first point comes from the first finished build step) + levels + spin/code points
   + 1 per finished build step (StromServer watches Site.Step / Phase Show, saves data.etapy, attribute Etapy).
   TWO STEPS (owner's wish 2026-12-27): a point UNLOCKS a rank (node.price points), then COINS BUY it. Only bought ranks give effects. Linear: unlock I -> buy I -> unlock II -> buy II.
   Unlocked-not-bought ranks: player attribute "StromOdemceno" ("dig_t1:2,..." = the unlocked rank, only ever bought+1) and data.odemceno in Strom_v1. Points left count unlocked ranks.
   Old saves: everything owned counts as unlocked AND bought. BuyEvent:FireServer(id) is the only entry: the server buys with Money if the next rank is unlocked
   (refused "Not enough coins"), otherwise unlocks with points. Coin price = StromData.coinPrice(node, rank) = 100 * StromData.levelFor(node, rank) (dig_t1: $100/$300/$500),
   size-3 tips 250 * level rounded to 500 (about 5000: $4,500-$6,500). StromClient shows "$price" in gold on unlocked nodes, the card button UNLOCK (green, points) / BUY $x (gold).
   Work jobs (WORK, Prace_*) no longer block buying. Use Vylepseni.rank / unlocked / coinPrice / nextRank / canBuy (returns ok, why: "unlock", "buy", "coins", "poor", "level",
   "locked", "max") / preview(player, nodeId) (stat change of the next rank), not node.effects directly.
   The economy of point 36 was simulated with the OLD base values and was not recounted yet. Build finish rewards were raised by 30 % (Stavby ECONOMY) because coins now also
   pay for upgrades, build PRICES stayed: builds come a bit slower on purpose. Not re-simulated.
44. RETIRED 2026-12-27 (owner: upgrades must never pop up, only on a button): VolbaClient is DISABLED (Enabled = false), do not enable it again; see point 48. Old text:
   PICK AN UPGRADE (VolbaClient): offers 3 nodes where Vylepseni.canBuy is ok (unlock with a point or buy with coins) and sends BuyEvent. During a round: a small
   strip at the left edge after every finished step, keys 1/2/3, gamepad X opens the big card; it never takes the mouse. At the end of a build: the big card (Zem look),
   above KonecClient's WHAT'S NEXT? window and closing with it. LATER = the "!" badge on the UPGRADE TREE icon pulses.
   2026-12-27 owner: no card may pop up in the lobby (no auto open on join / save load / arriving), and later: upgrades must not pop up during the game at all,
   VolbaClient is being replaced by a new upgrade menu (another Claude). Its unlock/buy labels were NOT updated, it only treats canBuy ok as "can pick".
45. BUILD TIMER (owner's wish): CasStavbyServer writes Site.StartedAt / FinishedAt, CasStavbyClient shows the time at the top centre for players on the site; gold when the build is done.
46. STAKES ARE A SMALL CO-OP JOB (owner's wish 2026-12-27): the stake is placed BY HAND (koliky has no placeTool any more), it then sticks out loose and a bit tilted.
   Module ServerScriptService.Koliky (no new local in KopaniServer, it is KopaniApi.Koliky): putPiece calls Koliky.placed(part) before the stake goes to Site.Marks, it registers the
   stake with Klikani (kind "zatlouct", attributes Volny = true, Rany = hits). Anybody hammers any loose stake: Koliky.HITS = 4 hits, each sinks it and straightens it, server checks
   phase, readyRoot cooldown (work speed), Vylepseni dosah, empty hands or stakes in hand; pays WORK_MONEY * remeslo per hit and counts it as Buffy.bench (index 1000+n).
   Hammered stakes sit SINK = 1.6 deeper than the outline (so a loose one still has its tip in the ground). runPieces waits until all stakes are placed AND hammered,
   Progress = (placed + hammered) / 2. Klikani.remove(part) takes the click away. KopaniClient: aiming at a loose stake gives the hammer (pickTool, or the hammer in the other hand
   while carrying stakes, hammerAim), text "Hammer in", hold to keep hitting. HudClient: empty hands + loose stake = "Hammer the stakes in" with arrow and dots.
   BatohClient: stake drops in by hand, dirt chips on every hit; the thud sound is a Sound in the stake played by the server. TutorialClient explains it.
47. SMOOTH PLACING (owner's wish 2026-12-27): client prediction, the server stays the judge. Module ReplicatedStorage.Pokladani (client only, shared by KopaniClient and BatohClient).
   On a click KopaniClient hides the outline and calls Pokladani.predict: a local copy of the piece (folder workspace.PokladaniKopie) flies from the top piece of the pile in the hands
   (Pokladani.handTop, set in addPile) to its slot in FLY = 0.22 s (arc, ease out, grows to full size), settles (small dip + 1.6 degree wobble) and taps (Pokladani.tap in BatohClient,
   sound and pitch by material family: wood / stone / bamboo / tiles / soft = turf, plants, straw, clay / fabric). Clay and turf do not fly: their smear / unroll animation runs on the copy
   right in place (Pokladani.special). When the real part arrives (Site.Building / Marks with Druh) BatohClient calls Pokladani.arrived: it is matched by position and material, kept
   hidden (LocalTransparencyModifier) until the copy has landed, then swapped in the same frame; BatohClient then plays no second drop animation. No real part within
   WAIT 0.6 s + 2 x ping = refused: the copy fades and the outline comes back (onRefused clears sent[]). Stakes, torch and ladder make no copy (NO_COPY), they keep their own animations.
   The hands show Pokladani.shown(CarryCount) = minus pieces still in the air, so the pile shrinks at the click and does not jump back when the server count arrives.
   Holding: even rhythm (nextAction += gap), an outline the crosshair crossed during the pause is remembered (Pokladani.queued, at most one) and placed right after it.
   KopaniServer only writes the real look on the outline for the copy: attributes Vzhled (Color3), VzhledMat, VzhledPruhl (Pristi.shape and runPieces). Outlines with Obrys
   (palm trunk) copy only that child, the rest of the model appears at the swap.
48. UPGRADES MENU (owner's wish 2026-12-27: "just a nice, clear upgrade menu", it REPLACES the night-forest upgrade tree). LocalScript StarterPlayerScripts.UpgradeMenuClient.
   A Zem earth window ("okno", "vyska" in portrait) titled UPGRADES, points (green) and coins (gold) top right, red X. 5 tabs DIG / CARRY / BUILD / MONEY / BAG (brown slabs,
   selected = gold, branch colour bar, gold count badge = nodes that can be unlocked or bought). Each tab = scrollable grid of stone cards sorted by node.level: icon (Ikony), name,
   rank pips (green = bought, gold = unlocked not bought, empty), text, the next change from Vylepseni.preview and ONE button: UNLOCK (green, points) / BUY $x (gold, coins) /
   grey NEED .. / LEVEL n / LOCKED - GET <neighbour> FIRST / MAXED (green, check). Button = BuyEvent:FireServer(id); success = card flash + coin sound (watches Strom, StromRanky,
   StromOdemceno), PowerEvent "Refused" reason shows in the hint line. Two columns on wide screens, one in portrait; window height follows the screen. Gamepad: L1/R1 tabs, B closes.
   OPENING: nothing opens by itself. MenuClient still owns it: key B, gamepad Y, the UPGRADES icon (renamed from UPGRADE TREE) and the money button call openMenu("Obchod");
   MenuClient then writes MenuHud attribute Stranka = "Obchod" and keeps MenuHud.Okno Visible (so the mouse is free, digging stops, side icons hide) but hides all of its children,
   UpgradeMenuClient draws its own ScreenGuis UpgradeMenu (DisplayOrder 11) + UpgradeStin (dim, 10) on top. Player attribute UpgradyOtevreno = true while it is open.
   The X is bound to MenuContext.Zavrit (and sets Okno.Visible = false as a fallback; MenuClient forgets the page then). Roblox Esc menu also closes it.
   StromClient (Enabled = false, attribute Poznamka) and ReplicatedStorage.StromVzhled are RETIRED, kept only as a backup: never enable StromClient together with UpgradeMenuClient.
   The old tree texts in points 16, 18 and 40 about the tree LOOK (Blender render, POSITION, curve) no longer matter for players; node data in StromData is still used.
   PLANTS (point 26): StavbyPlany.freePlants moves bushes, ferns and flowers standing on the ground out of poles, walls and stones to the nearest free spot (max 4 studs, never over the pit).
50. TALL GRASS AND WHERE TO DIG (owner's wish 2026-12-27). Round order: 1 stakes, 2 "Cut the Tall Grass", 3 stairs (only builds without a plan), then the pit, then the build.
   Grass: ServerScriptService.Sekani (KopaniApi.Sekani) puts invisible squares "Porost" into Site.Trava when the round starts (at most about 70, bigger in bigger pits), PorostClient draws the tufts
   (TravaTrsy.trs_b) and the fall. Phase = "Dig" with Site.DigStage = "Grass": KopaniClient gives the scythe (tool id kosa, model Nastroje.kosa) and sends DigEvent(point), KopaniServer
   checks tool, pace and reach and calls Sekani.cut. Mowing pays nothing, so the total pay of a build is unchanged. TravaClient keeps its low tufts away where the grass was cut.
   Anything that reacts to Phase == "Dig" must count with DigStage "Grass" (no cells exist yet).
   Where to dig (owner's wish: only lightly visible, a label and a thin border around the whole area, never single blocks): KopejTadyClient groups the remaining dirt, draws one thin
   half transparent box around the nearest group and writes its middle to the local attribute Site.KopejBod, HudClient puts the "Dig here" arrow there. While DigStage = "Stairs"
   there is a thin blue frame on the ground around the stairs instead of the box.
   The old see-through stair shape deep in the ground (TvarSchodu) is gone, from above it looked shifted and players dug in the wrong place.
]]
return {}
