# EarthCrafter

Co-op Roblox game: players step into a room in the lobby, pick one of 30 builds, dig the pit, carry and work materials, and build it piece by piece. All player-visible text is English.

AI assistants and new contributors: read [AGENTS.md](AGENTS.md) first, then the design notes in [src/ServerScriptService/README_FOR_CLAUDE.luau](src/ServerScriptService/README_FOR_CLAUDE.luau).

## What is where

| Path | Content |
|---|---|
| `src/` | Every script the game uses, same tree as in Roblox Studio |
| `default.project.json` | Rojo project (syncs `src/` into Studio, never deletes other instances) |
| `docs/place-tree.md` | Text overview of the whole place: map, models, remotes, positions, attributes |
| `docs/service-properties.json` | Lighting, Workspace, Terrain, StarterPlayer settings |
| `place/*.rbxm` | Full binary snapshot of the place, one file per service, plus the terrain |
| `blender/` | Python scripts that generate the models and icons |
| `nastroje/ kolecko/ stroj/ stromy/ stromy2/ rekvizity/ pavilon/ zakladna/ plany/ tabule/` | Models and renders: tools, wheelbarrow, dirt machine, trees, props, start pavilion, jungle base, building plans, build photos |
| `ikony/ materialy/` | Upgrade tree icons, material textures |
| `ZADANI_*.md` | Briefs used for the graphics and the jungle base |

## Script map

| Script | Job |
|---|---|
| `ServerScriptService/KopaniServer` | Main loop: lobby rooms, digging, materials, building, end of a round |
| `ServerScriptService/MenuServer`, `StromServer` | Levels, XP, money and saving; upgrade tree |
| `ReplicatedStorage/Stavby`, `StavbyPlany`, `Zakladna/Plany/*` | Definitions of all builds, materials and pieces |
| `StarterPlayerScripts/KopaniClient` | First person view, tools, digging and placing |
| `StarterPlayerScripts/BatohClient` | Dirt bag, carried material, wheelbarrow |
| `StarterPlayerScripts/HudClient` | Task text, goal arrow, progress |
| `StarterPlayerScripts/VyberClient` | Lobby room window (pick a build, player count, START) |
| `StarterPlayerScripts/KonecClient` | End of a build, leaving a build |
| `ReplicatedFirst/PrechodClient` | Loading screen and transitions |
| `Zakladna*` | Separate jungle base mode, hidden in the menu |

Names in code are mostly Czech: stavba = build, kopání = digging, lopata = shovel, krumpáč = pickaxe, kolečko = wheelbarrow, stroj = machine, studna = well, batoh = bag, strom = (upgrade) tree, místnost / pole = room / pad, základna = base.

File endings: `.server.luau` = Script, `.client.luau` = LocalScript, `.luau` = ModuleScript, `init.*` = a script that has children, `*.meta.json` = extra settings such as a disabled script.
