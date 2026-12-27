# malis
Doing now: nothing

## 2026-12-27 One look for the whole UI: a cut through the earth
- Done: windows are soil with grass on top, buttons and cards are stone slabs (our own Blender pictures). Covers the build picker, room panel, menu, skin shop, HUD bars, tutorial, end window and the buttons in the upgrade tree. Only the look changed: keys, texts, prices, rewards and saving are the same.
- Changed: Menu/Zem (new, shared look), VyberClient, MenuClient, SkinyStranka, HudClient, KonecClient, TutorialClient, BatohClient, StromClient, README_FOR_CLAUDE (points 13, 17, 19, 31, 32, new 40), blender/ui_zem.py (new), ui/ (new pictures)
- Studio: yes. The 7 pictures are uploaded to Roblox, ids are in Menu/Zem. The game is not published yet.
- Checked in Play: PC, iPhone 14 landscape and portrait. Picker, menu pages, skin shop, tree card, tutorial, end window (tutorial lesson, bag and end window with made-up state).
- Not tested / next: tablet, gamepad, two players, a whole build from start to end, LEVEL UP banner, leave window. On a phone in landscape the tutorial lesson covers the end of the XP bar.

## 2026-12-27 Upgrade tree is a real tree
- Done: new look of the upgrade tree. A Blender picture of a night forest and a cut through the soil: BUILD, CARRY, MONEY are branches, DIG and BAG are roots. Bought branches glow, leaves and mushrooms grow with every upgrade. Dark plain plates and card. Prices, levels, jobs, links and node ids did not change.
- Changed: StromData (positions, curve, colours), StromVzhled, StromClient, README_FOR_CLAUDE (point 18), docs/tree-check, blender/strom.py + strom_dily.py (new), strom/ (new pictures)
- Studio: yes. The 10 pictures are uploaded to Roblox, ids are in StromVzhled.
- Checked in Play with made-up progress: whole tree, close up, card, celebration, iPhone 17 Pro landscape. The BUILT stamp shows too (made-up numbers).
- Not tested / next: a real purchase, portrait, tablet, a slow phone. BUILT after a really finished build and after a rejoin.

## 2026-12-27 BUILT stamp in the build picker
- Done: a build the player has already finished has a green stamp BUILT (BUILT x2, x3...) on its card. Finished builds are counted for everybody who worked and saved in Strom_v1 as data.hotovo. Older finishes are not known, counting starts now.
- Changed: StromServer, SilyServer, VyberClient, README_FOR_CLAUDE (point 37)
- Studio: yes
- Not tested / next: compiles, not played yet. Finish a build, check the stamp, rejoin and check it again.

## 2026-12-27 Scripts exported from Studio
- Done: src/ is the same as Studio again (117 scripts compared). Adds what was only in Studio: the campfire tutorial, prices + levels + finish rewards of builds, and the skin shop from claude3/skin-shop.
- Changed: Stavby, MenuData, MenuServer, MenuClient, StromServer, SilyServer, VyberClient, KonecClient, TutorialClient (new), TutorialServer (new), README_FOR_CLAUDE + the 7 skin shop scripts
- Studio: yes, nothing was changed there.
- Not tested / next: export only, not played by the AI. place/ and docs/place-tree.md are still from 2026-12-26.

## 2026-12-26 Upgrades are a grind, a harder start, one wooden look for the UI
- Done: every upgrade now also needs a finished job of its branch: dig blocks, carry pieces for some steps, place pieces, earn money or empty dirt at the machine. The card shows a job bar, the node shows percent. Jobs grow with the level (StromData.WORK). A bought upgrade uses its work up. Saved in Strom_v1 as data.prace, old saves start with the work of the upgrades they own.
- Done: harder start. Smaller shovel (1.7), bag (180) and hands (8), no free point, slower levels, the first pits are 3 deep instead of 2. The first upgrades are stronger, a full tree gives the same totals as before.
- Done: new look of the upgrade tree: blueprint background with a grid, wooden plates, paper card, the whole tree is drawn as dots and the ends of the branches are visible from the start. The end window, the leave window and the XP and bag bars are wooden now like the rest.
- Changed: StromData, StromVzhled, StromClient, StromServer, Vylepseni, Buffy, MenuData (only xpNeeded), StavbyPlany (depths), MenuClient, KonecClient, BatohClient, README_FOR_CLAUDE, docs/tree-check
- Studio: yes. A computer model of a solo player gives about one upgrade per round, 26 of 62 after 160 minutes.
- Not played yet: the look on a real screen, phone and tablet, the feel of the harder start.

## 2026-12-26 Big upgrade tree with buffs you can feel, clearer start and end of a round
- Done: the tree has 62 upgrades in 5 branches with side paths. New invisible buffs: digging or placing without a break gets faster, every 8th dig is a double bite, a short run after emptying the bag or finishing a step, a bonus for working next to a friend, a coin streak and more. The new module Buffy decides on the server, BuffyClient shows a tiny white text. All old node ids are kept. The full tree costs 75 points, a level 50 player has 50.
- Done: placing upgrades now also work while holding the button. The bigger bucket no longer halves the pay for water.
- Done: the end of a round shows earned money, XP and level and the next build to save for. The lobby hint mentions unspent skill points. The picker has a build selected already. Hints say "hold" where holding works.
- Fixed: material put down on another pile could never be picked up again and the build could not be finished. Also: a late crew stuck on its private server, a player with material stuck in a deep pit, drops climbing onto roofs, endless pay for buckets in a full pool, loaded savings shown as "+$", a ladder preview rebuilt every frame.
- Changed: StromData, StromVzhled, Vylepseni, Buffy (new), BuffyClient (new), KopaniServer, KopaniClient, BehClient, BatohClient, MinceClient, HudClient, KonecClient + Oblet, MenuClient, MenuServer, VyberClient, StavbyPlany, README_FOR_CLAUDE. After a change of the tree run `node docs/tree-check/overlap_check.js`.
- Studio: yes. In Studio TutorialClient (not in this repo) got new texts too, and MenuClient shows finish XP by stars there.
- Checked in Edit only: every script compiles, the buff counting was run with a test player. Not played yet: feel, phone and tablet, two or more players. Coin buffs raise the pay a little, the prices were not recounted.

## 2026-12-26 Quicker start of the upgrade tree
- Done: a new player has one point at once, the first six levels need much less XP (level 2 after 60 XP instead of 300), the next nodes open at level 3, 5, 8 and 12 (was 5, 10, 15, 20). The first nodes are stronger, the last ones weaker, a full tree gives the same totals as before. Locked nodes are hidden, the tree grows as the player buys.
- Done: test as a new player in Studio, ServerStorage attribute NovyHrac = your UserId. Nothing is loaded or saved then.
- Changed: StromData, StromVzhled, MenuData (only xpNeeded), StromServer, MenuServer, README_FOR_CLAUDE
- Studio: yes. MenuData in Studio also has other finish XP (by stars), that change is not mine and is not in this branch.
- Not tested in a running game yet.

## 2026-12-26 Money in small bits for every piece of work
- Done: every dig pays at once (80 % of the dirt price, the rest at the machine), every placed part, workbench hit and bucket pays too. "+$" pops at the crosshair with a quiet coin sound. Placed parts pay 6 instead of 4.
- Done: holding the left button after the first part places every outline the crosshair sweeps over (no autopilot).
- Fixed: in co-op two players could prepare the same part twice, the extra planks then stayed on the workbench and nobody could take them. Piles now give only what can be placed now and what nobody else already carries (`pileFree` in KopaniServer). The hint skips a bench whose material cannot be placed yet.
- Changed: MinceClient (new), KopaniClient, HudClient, KopaniServer, Vylepseni, StromData (texts), README_FOR_CLAUDE
- Studio: yes
- Seen while the owner played a round: digging, placing, workbench and money work, no errors. Not tested: phone and tablet. TutorialClient still says that money comes from the machine, its author should change the two sentences.

## 2026-12-26 Everything by click, things stay on the ground, no wheelbarrow, higher prices
- Done: piles, workbenches, well and ladders are used with a left click (new module Klikani, no E key in the rounds). Right-click puts the carried material on the ground, it stays there and anybody can pick it up. The wheelbarrow is gone (code, lobby stand, two tree nodes; points spent on them come back). Build prices are 5x higher ($2,500 to $300,000).
- Changed: Klikani (new), KopaniServer, KopaniClient, HudClient, StromServer, StromData, Vylepseni, Stavby, KopaniApi, Jadro, BatohClient, BehClient, VodaClient, NapovedaClient, IkonkyClient, InventarClient, ZakladnaClient, MenuData, README_FOR_CLAUDE. KoleckoClient removed.
- Studio: yes. The old wheelbarrow things are in ServerStorage.OdlozenoZeHry. The place snapshot in this repo still has them.
- In Studio there is also a tutorial and a skin shop made by others, not exported here (Stavby in Studio has the tutorial lines on top of this version).
- Not tested / next: nothing of this was played yet (the owner was playing the older version), phone and tablet.

## 2026-12-26 Builds are unlocked with money, bag not visible
- Done: the first three builds are free, the others are bought in the picker ($500 to $60,000, table PRICES in Stavby). Bought builds are saved in Strom_v1 with the money. Only the host needs to own the build. The dirt bag still works but is no longer drawn on the character.
- Changed: Stavby, StromServer, KopaniServer, VyberClient, KopaniClient, README_FOR_CLAUDE
- Studio: yes
- Not tested / next: buying in a running game (the owner was playing), phone and tablet.

## 2026-12-26 Timber UI from Codex in Studio
- Done: merged codex/hud-and-rooms and claude3/transitions-fire, wrote VyberClient, MenuClient, HudClient and README_FOR_CLAUDE to Studio. Lucky Spin switch (MenuData.SPIN_ON, off for now) was made by somebody else in Studio; it is kept and exported here.
- Changed: MenuClient (merge), MenuData, MenuServer (export only)
- Studio: yes
- Seen in a live test with 3 players on desktop: crew panel, task card, money, menu icons. Not tested / next: the new timber picker, phone and tablet, end window.

## 2026-12-26 New UI (PR #1) in Studio, overlap fixes
- Done: the five scripts from PR #1 are in Studio. Fixed on phone and tablet: Leave covered the money, the hint and the goal arrow covered PLACE, PLACE covered the jump button on tablets, menu icons showed behind the build picker, the Leave window was see-through.
- Changed: HudClient, MenuClient, VyberClient, BatohClient, KonecClient, KopaniClient. PrechodClient and Placnuti: newer versions made by others in Studio, only exported.
- Studio: yes, all 109 scripts match
- Tested in the device simulator: 1366x768, 640x480, iPhone 17 Pro, Galaxy A06, iPad (picker, room panel, build HUD, Leave window, end window; not every window on every device). The bag, carried item and end window were shown by setting attributes, not by playing a whole round.
- Not tested / next: a real phone, rooms with two or more players

## 2026-12-26 Lobby rooms, natural build site
- Done: 5 lobby rooms instead of voting, meadow instead of the sand plot, BUILD SITE gate on the site removed, spinning wheelbarrow in the lobby fixed.
- Changed: KopaniServer, VyberClient, PrechodClient, HudClient, KonecClient, MenuServer, MenuClient, BatohClient, KopaniClient, map
- Studio: yes
- Not tested / next: rooms with several players, second crew on its own server
