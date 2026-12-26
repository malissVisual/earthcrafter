# Better graphics: shared rules for the team

Game: Roblox co-op dig-and-build game (kids, first person, PC + phones). Players dig a pit on an island and build a pool / underground house piece by piece.
Goal: the build island and the things players touch should look as good as the lobby. Done = screenshots from player height look hand-made and consistent, nothing looks like a raw Roblox block, no script errors, and it still runs on phones.

## Style (decided, do not change)
Stylised, chunky, bevelled, cartoon-clean, natural colours. References to look at first:
- Lobby (screenshot from camera 579,8,40 looking at 579,8,-20): timber houses, stone paths, flowers.
- `C:\Users\malis\STAVBA\stroj\nahled.png`, `C:\Users\malis\STAVBA\kolecko\nahled.png` (our Blender models).
Palette: wood 176 116 62 / dark wood 110 76 48, orange 222 84 44, yellow 247 190 44, light metal 156 166 180, dark metal 58 62 74, brass 214 160 70, stone 150 146 140, clay 196 138 92, turf 98 150 66, cream 250 241 220.
Lighting is already set by the lead (Realistic style, sharp shadows). Judge your work in it, never change it (unless you are the nature/effects agent and your brief says so).

## Studio
Roblox Studio MCP, studio_id `c1e71d51-345e-4afb-b575-6d36e8ccc2a0` (place TEST, shared live with other people). Load the tools with ToolSearch.
- Work in the Edit datamodel only. NEVER start or stop Play, never touch the mouse/keyboard tools. If Studio is in Play, someone is testing: Edit still works through datamodel_type "Edit".
- Several agents and people edit at once. Change only what your brief lists. Read live state right before every change. Never delete anything you did not create: move replaced originals to `ServerStorage.KopaniZaloha` in a folder named after your role.
- Script edits: read live `Source`, replace exact text that occurs once, check with `loadstring`, check the source did not change meanwhile, write with `ScriptEditorService:UpdateSourceAsync`. Finish each batch with `ChangeHistoryService:SetWaypoint`.
- Long loops: `task.wait()` between chunks.
- All text players can see is ENGLISH. Code comments in Czech.
- Site: pit centre (5.35, 0, 22.35), pit 36 x 28, 8 deep; fence x -34.5..37.5, z -6..56.5; ground y 0; sea level y -4.

## Blender
`"/c/Program Files/Blender Foundation/Blender 5.2/blender.exe" -b --factory-startup -t 6 --python-exit-code 1 --python script.py`
Only ONE Blender may run on this computer at a time. Before each run take the lock: `until mkdir /c/Users/malis/STAVBA/.blender_zamek 2>/dev/null; do sleep 5; done`, and always release it afterwards (`rmdir`, also when Blender fails).
Look at `C:\Users\malis\STAVBA\blender\kolecko.py` and `stroj.py` for a working pattern (bevels, export, JSON, renders, re-import check).
Frame: Roblox axes, studs, Y up, FRONT = -Z, origin on the ground in the middle. One mesh per colour/material, no textures, closed meshes, no node transforms. JSON in the format of `C:\Users\malis\STAVBA\stroj\stroj.json`.
Python is not installed; use Blender's Python or `node`.

## Not allowed
No uploads to Roblox or anywhere else, no publishing, no git, no changes to `C:\Users\malis\SIMULATOR`, no permission changes. The lead does uploads and puts models into the game.

## Report
Short: what you made, exact files / instances, what you checked and how, what is still weak or untested. Look at your own renders/screenshots and improve the weakest thing before you report.
