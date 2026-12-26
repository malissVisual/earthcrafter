# Instructions for AI assistants (ChatGPT, Claude, Codex, ...)

Read this, then `src/ServerScriptService/README_FOR_CLAUDE.luau` (design decisions of the owner, numbered). Look up the map in `docs/place-tree.md`; the `.rbxm` files are binary.

## Rules

1. Every text a player can see is ENGLISH. Talk to the team in Czech, short and simple.
2. Do not rename internal ids, attributes, instances or data store keys, even the Czech ones. Scripts and saved data depend on them.
3. Follow the owner's wishes in README_FOR_CLAUDE. Do not bring back removed features.
4. The server decides what is dug, placed, paid and saved. Never trust the client.
5. Change only what the task needs. Several people work on the game at the same time.
6. When you change how something works, update the matching point in README_FOR_CLAUDE.
7. Never commit passwords, API keys, cookies or personal data. This repository is public.

## Where the truth is

The game lives in Roblox Studio (Team Create). This repository does NOT sync by itself.

- **Scripts:** `src/`. May be older than Studio if somebody edited there and did not export.
- **Map, models, UI instances, remotes:** only in Studio. `place/` is a snapshot from 2026-12-26. For scripts trust `src/`, not the copies inside `place/`.
- `src/Workspace/...` is for reading only, it is not part of the Rojo project.

## Working together (several people, each with an own AI)

**Before you start:** `git pull`, read the newest entries in every file in `progress/`, so you know what the others do. Do not work on something another person has under "Doing now".

**While you work**
- Own branch: `git switch -c name/short-task`. Never push to `main` directly, never force push.
- Changed a script in Studio? Save exactly the same source to its file in `src/` too. Read the live source in Studio right before every edit.
- New script in Studio = new file in `src/`, deleted script = delete the file.

**When you finish a step**
1. Write it in your own file `progress/<name>.md` (create it on first use, change only your own file).
2. Commit only the files you changed, `git pull --rebase origin main`, push your branch, open a pull request.
3. On a conflict keep the work of both sides. If you cannot tell which version is right, ask the people, do not guess.

Format of a progress file, newest on top, a few lines per step:

```
# <name>
Doing now: <task, scripts you are changing>

## 2026-12-26 <task>
- Done: ...
- Changed: src/...
- Studio: yes / no (is it already in Studio?)
- Not tested / next: ...
```

### Rojo

`rojo serve`, then Connect in the Rojo plugin (Rojo 7.7). Only one person at a time.

**Warning:** connecting overwrites the scripts in Studio with the versions from `src/`. If somebody edited scripts directly in Studio, export them to `src/` and commit first, or their work is lost. Read the list of changes in the plugin before you accept it.

### Export from Studio to the repo

With a Studio MCP connection read `Source` of each script under ServerScriptService, ReplicatedStorage, ReplicatedFirst and StarterPlayerScripts and write it to the same path in `src/`. Compare lengths afterwards. By hand: copy the script text into its file.

### Restore the place from `place/`

Studio: right click the service, Insert > Import from file, pick the `.rbxm`. Scripts are included. `Terrain.rbxm` holds a TerrainRegion with the attribute `Corner`; paste it from the command bar (region selected):

```lua
local r = game.Selection:Get()[1]
local c = r:GetAttribute("Corner")
workspace.Terrain:PasteRegion(r, Vector3int16.new(c.X, c.Y, c.Z), true)
```

Service settings are in `docs/service-properties.json`. Meshes, images and sounds are Roblox asset ids and are not in the files.

## Checking a change

There are no automated tests. `rojo build -o test.rbxl` checks only the project structure. Test the game with Play in Studio, for anything with more players with a Team Test or a local server with 2+ players. Say clearly what was not tested.

Not verified in a live game yet: lobby rooms with several players, and sending a second crew to its own reserved server (`sendCrew`, `onArrival` in KopaniServer).
