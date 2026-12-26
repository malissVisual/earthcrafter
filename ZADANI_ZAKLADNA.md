# JUNGLE BASE: shared contract for the team

The user (writes Czech, plays with two friends) wants permanent, detailed buildings on a jungle base, inspired by the YouTube channel Primitive Survival Tool. "The player starts with practically nothing and builds a huge luxury jungle base with their own hands." Priorities: satisfying step-by-step building, visual progress, wanting to continue. Reference pictures (look at them): `C:\Users\malis\STAVBA\zakladna\predlohy\01_tabor.png`, `02_pod_zemi.png`, `03_nad_vodou.png`.

Read `C:\Users\malis\STAVBA\ZADANI_GRAFIKA.md` too: its Studio, Blender-lock, "Not allowed" and Report rules are binding here. Style there is for the building site; for the base use: bamboo, logs, leaves, stone, orange clay earth, ropes, turquoise water, warm torches and lanterns, red hibiscus flowers. All text for players ENGLISH, code comments CZECH, existing code style (tabs, small functions, Czech names of scripts).

## Decisions (final)
- The existing round game (pit site, lobby, voting) stays as it is and earns the money. The base is a separate permanent place: a jungle island with 4 plots. Each player owns one plot and their buildings are saved. Friends can gather, deliver and work on your plot too; only the owner places, upgrades, moves and removes.
- Player attribute `NaZakladne` = true while on the base island. KopaniServer already leaves such players alone (no teleport, no tool reset, not counted in votes).
- Resources: `ReplicatedStorage.Zakladna.Suroviny`, player attributes `Sur_<id>`. There is no mineral bag use at the base. Limit per resource = attribute `SurLimit` (start 150), raised by storage buildings.
- Building = PLACE a blueprint (coins, `plan.price`) -> WORK on it stage by stage -> finished -> UPGRADES (each is one more stage). One click = one unit of a needed resource used from the clicking player's store + a few pieces of the stage appear with a pop, hammering/digging sound and dust. Stages whose first task is digging show the ground really going down, layer by layer. The player must look at the building.
- Points: each finished building gives `plan.points` once per building id (a second copy gives 25 %), upgrades give points/4 each. `Katalog.TIERS` says when a tier opens.

## Ready modules (lead's; change only what your brief says): ReplicatedStorage.Zakladna
- `Dily`: building kit. `Dily.LIST[id] = {size, color, solid}`, `Dily.make(id, cframe, size?, color?) -> Model`. The frame is the CENTRE of the piece box. Real meshes come as child folders later; until then coloured boxes show. Pieces may be stretched by `size`.
- `Stavitel.make(plan, originCFrame, level) -> {stages = {{name, pieces, digs, waters}}, uses}`; builder methods `b:stage(n)`, `b:add(id, cframe, size?, color?)`, `b:box(size, cframe, color, material?, solid?)`, `b:dig(center, size)`, `b:water(center, size)`, `b:use(kind, cframe)`.
- `Suroviny`, `Katalog` (tiers, list, checks), folder `Plany` (one ModuleScript per building).
- RemoteEvents `BaseEvent` (client -> server) and `BaseFx` (server -> clients).
Read their live source first, they are short.

## A plan (ModuleScript in Plany)
```lua
return {
	id = "primitive_shelter", name = "Primitive Shelter", info = "A leafy roof over your head. Sleep here to run faster.",
	tier = 1, order = 1, price = 0, points = 10,
	size = Vector3.new(12, 8, 10),      -- footprint X, height above ground, footprint Z (even numbers)
	place = "land",                     -- "shore": the back half stands on land, the front (-Z) reaches over water
	stages = { { name = "Poles", need = { bamboo = 8 } }, { name = "Roof", need = { leaves = 10, rope = 2 } } },
	upgrades = { { name = "Cozy Camp", info = "Longer boost", price = 50, need = { wood = 6 }, build = function(b) ... end } },
	build = function(b) b:stage(1) ... b:stage(2) ... b:use("bed", CFrame.new(...)) end,
}
```
Coordinates: origin = middle of the footprint on the ground, y up, FRONT = -Z. Everything stays inside the footprint (roofs may overhang 1 stud). Underground: ground is solid down to y = -12 (hard limit); `b:dig` boxes open the terrain, walls get `clay_wall` pieces, always with stairs a player can walk (4 x 4 x 4 stairs are walkable, landings where they turn) and at least 6 studs of head room. The first stages of an underground building are digs.

Balance guide (total need over all stages / price / points): T1 15-45 units, 0-100 coins, 8-15 points. T2 60-140, 150-600, 25-40. T3 180-360, 1,000-3,500, 60-100. T4 500-900, 6,000-20,000, 180-250. T1 uses only bamboo, wood, leaves, stone, rope (clay from the kitchen on); bricks need the Clay Furnace; iron from T3 on. One unit must reveal something: at least 1 piece per 2 units.
Piece budget (Models from the kit): T1 max 70, T2 max 140, T3 max 260, T4 max 420.

## `use` kinds (ZakladnaFunkce handles them; one word, position = where the player stands/looks)
`bed` rest: speed and gather boost; `fire` cooking: buy a meal boost with leaves/wood; `kitchen` better meals; `storage` +SurLimit; `rain` water barrel: free growth for farm, small income; `furnace` clay+wood -> bricks; `fish` fishing mini game for coins; `farm` plant, wait, harvest; `mill` turns wood -> rope/planks income, automatic; `lookout` telescope view + marks rare nodes; `swim` pool: happiness boost while swimming; `guest` guest rooms: coins over time; `shrine` temple: daily blessing; `bench` sit; `boat` fast travel around the island; `chest` alias of storage. New kinds: tell the lead.

## Replicated state (server writes, client reads)
- `workspace.Ostrov` (Folder): `Pozemek1..4` (Model, PrimaryPart `Zem` = invisible flat box over the buildable area incl. shore strip, attribute `Majitel` = UserId or nil, `Jmeno`), child Folder `Stavby`; `Prichod` (spawn part), `Navrat` (part with prompt back to the lobby), Folder `Zdroje` (gather nodes, attributes `Surovina`, `Zbyva`).
- Each placed building: Model `Stavby.<uid>` with attributes `Plan`, `Majitel`, `Faze` (current stage index, base stages then upgrades), `Hotovo` (units done in this stage, plus per-resource `H_<id>`), `Uroven` (finished upgrades), `Dokonceno` (bool, base building complete), `Frame` (CFrame origin). Children: `Dilky` (Folder of finished pieces), `Mista` (Folder of invisible parts per use spot, attribute `Druh`), `Obrys` (thin outline on the ground while unfinished).
- Player attributes: `NaZakladne`, `Pozemek` (1..4), `Body` (points), `Uroven_zakladny` (open tier), `Sur_*`, `SurLimit`.

## Remotes
`BaseEvent:FireServer(action, ...)`: `"go"`, `"leave"`, `"place", planId, x, z, rot(0-3)` (x, z in studs local to Zem, on GRID), `"work", uid`, `"upgrade", uid`, `"move", uid, x, z, rot`, `"remove", uid`, `"gather", node`, `"use", uid, kind, extra?`. Everything is validated and rate-limited on the server (work at most 6/s).
`BaseFx:FireAllClients/FireClient(kind, ...)`: `"piece", uid, stage, {indexes}`, `"stage", uid`, `"done", uid`, `"placed", uid`, `"gather", node, player, id, amount`, `"error", text`, `"tier", tier`, `"use", kind, data`.
Pure rule functions shared by server and client live in `ReplicatedStorage.Zakladna.Pravidla` (owner: core server agent): `Pravidla.canPlace(plotModel, plan, x, z, rot, ignoreUid) -> (boolean, reason)`, `Pravidla.frameOf(plotModel, x, z, rot) -> CFrame`.

## Ownership of scripts
- World agent: `workspace.Ostrov` geometry, terrain x -900..-300, z -330..330.
- Core server agent: `ServerScriptService.ZakladnaServer`, `Zakladna.Pravidla`, saving.
- Client agent: `StarterPlayerScripts.ZakladnaClient`, `ZakladnaMenu` (more modules if needed under `StarterPlayerScripts.ZakladnaUI`).
- Gather/functions agent: `ServerScriptService.ZakladnaFunkce`, `StarterPlayerScripts.ZakladnaFunkceClient`.
- Designers: only their ModuleScripts in `Plany`.
- Lead: everything else, uploads, Play tests. Nobody else starts Play, uses mouse/keyboard tools, or edits KopaniServer/KopaniClient/friends' scripts (MenuServer, MenuClient, MenuData, IkonkyClient).

Test in Edit by cloning modules (require caches!) and by building previews in `workspace.NahledZakladny_<role>` near x -600, y 300 (high above, one folder per agent, delete at the end).
