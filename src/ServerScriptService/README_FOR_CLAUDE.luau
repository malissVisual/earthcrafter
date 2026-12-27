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
	12. Placing: one click = the one part the player looks at. HOLDING the button after the first part places every outline the player sweeps the
	   crosshair over, never anything else (owner's wish: no autopilot, holding in KopaniClient). Piles hold the exact amount
	   needed; what is carried or lies on the ground is missing from the pile. Pools are filled by players with the
	   bucket from the well (Workspace.Studna, attribute Voda, VodaClient).
	13. Owner's wish: Keep white guidance text with a soft stroke and smooth fades. The task card is the exception.
	   Its dark earth plate shows the percentage beside the step above a slim bar. The hint wraps between controls or moves above them on narrow desktop windows. HudClient draws
	   the task, one instruction "what to do now", the held thing and the white arrow to the next goal. IkonkyClient, NapovedaClient
	   and InventarClient are replaced and disabled. New on-screen text should use the same style.
	   The view (hands, run bob, landing, FOV kick) is in KopaniClient (moveView); MenuClient only publishes the attribute Fov.
	14. Models from Blender: ReplicatedStorage.Kousky (material pieces), StavenisteDekorace.Rekvizity (fence, gate, benches...).
	   Old parts with the attribute JenKolize are invisible on purpose, they are the collision. Backups: ServerStorage.KopaniZaloha.
	19. Owner's wish: ALL buildings are in the normal rounds and are picked in the circle (30 builds, 1 to 5 stars = def.stars). The 27 big ones come from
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
	   End of a build (Phase Show): KonecClient.Oblet flies a drone around Site.Building with BUILD COMPLETE!, then KonecClient opens the WHAT'S NEXT? window (earth look, point 40).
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
	   of the pit and click. Stavby.ladderSpot finds the place for both server and client, Site.Zebriky holds the standing ones. The old notice
	   board is in ServerStorage.OdlozenoZeHry.
	24. Outlines (Site.Ghosts) are visible ONLY for the material the player holds (tintGhosts in KopaniClient), the arrow leads to the nearest one.
	25. The pile in the hands shows the REAL number of pieces (Kousky.pile lays them out: hands, workbench and ground). In the Build phase soft dots on the
	   ground lead to the goal (HudClient: goal.walk, moveDots) and the target glows (goal.cell). Owner's wish: guide gently, do not cover the view.
	26. Furniture and fires are ASSEMBLED by the players, nothing big comes ready made (owner's wish). RECIPES in StavbyPlany split a kit item into steps
	   (bed = planks frame, then fabric), piece.waits = the part that has to stand first. Campfires are stones + logs (layCampfire). All flames wait for the
	   last stage and are lit with the material "pochoden" (Torch). Piles show the real number of pieces.
	27. The building plot never changes its surface (owner's wish): it is a MEADOW from the start to the end, no sand, no covers. Untouched top cells look exactly like the plot around (SURFACE).
	   After the stakes the pit is outlined by white lines on the ground (drawLines, follows depthAt) and the stakes sink away.
	28. LAYOUT of the site: everything the players use is on the WEST / south-west side (machine and well in the north-west corner, piles, wood, workbenches,
	   ladders, crates). The east side stays empty for building. The decorative campfire is in ServerStorage.OdlozenoZeHry.OhnisteUStolu, do not bring it back.
	29. A player can leave a running build: button / key H (KonecClient) -> EndVoteEvent "leave" -> attribute VLobby. The others keep building, the player
	   comes back through the lobby circle. When nobody stays, the main loop cancels playRound and a new choice starts. Use atSite() for the players who are
	   really building, inRound() also counts those who left.
	30. The site is a forest clearing (owner's wish: it must blend with nature, no prepared rectangle): Terrain grass and trampled earth around the pit,
	   LeafyGrass parts only in and right next to the pit. No roof over the workbenches, no plank floor, no fence around, no stone ring. No BUILD SITE gate on the site either (the owner did not like it). The well stands aside at
	   (-15, -9.5). Old things are in ServerStorage.OdlozenoZeHry.StavenistePlac (also the old terrain as a TerrainRegion).
	31. VyberClient shows one card in portrait or two in landscape. The window is a cut through the earth (point 40).
	   The selected build is the light card with a gold button, the others are brown. Gold also marks the difficulty of the first visible card. Green confirms the room.
	   On narrow portrait screens the crew actions move below the photo and title. VyberOtevren hides the side icons and money during selection.
	   MenuClient reserves space for the task on touch devices. Keep its task scale in sync with HudClient.
	   LOBBY ROOMS: Workspace.Mistnosti.Pole1..5 (5 circles). First player on a circle = host, picks the build and the number of players (VyberClient),
	   CREATE ROOM, then START at once or wait for friends (a full room starts itself). KopaniServer ("Políčka v lobby") owns the state, RoomEvent sends
	   create / edit / start / join. Circle attributes: Stav, Host, HostName, Build, Max, Count, Names. Player attributes: Pole, VPoli, StartAt, Parta.
	   VLobby = true for EVERYBODY who is not building now (also new players). Only one crew fits on the site: in the live game the next crew goes to its own
	   reserved server (sendCrew, onArrival), in Studio it waits in line. Voting (VoteEvent, Votes_*) is gone.
	32. OhenClient = lighting a fire (owner's wish): the torch in the player's hand touches the wood, it smoulders, flares up and then crackles. It reacts to a "Kus" with
	   Druh == "pochoden" in Site.Building (that branch was removed from BatohClient). While it burns up, the local player attribute Zapaluje is set and KonecClient waits with the drone.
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
	   Change the colour of a slab only through BackgroundColor3. Zem.slab draws the text of a button in the child Napis, keep writing to the button's own Text.
	   Colours: green = confirm, gold = money and selection, red = close, brown = select, grey = locked. The grass sticks out above the frame, leave about 34 px there.
	   The pictures are made by blender/ui_zem.py (folder ui/). The upgrade tree keeps its own dark plates, only its coloured buttons are stone.
]]
return {}
