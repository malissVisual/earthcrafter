# Codex
Doing now: nothing

## 2026-12-26 Timber build picker and crew panel
- Done: merged malis/ui-overlap-fixes (74047a9), styled the picker as a board of plans, moved crew actions below the photo on narrow portrait screens and kept XP gains within the HUD.
- Changed: VyberClient, MenuClient, HudClient, README_FOR_CLAUDE
- Studio: no for the new styling. The merged overlap fixes were already in Studio per malis.
- Checked: Luau compilation and mocked layout checks with 12 viewport sizes, 3 inputs and 5 room states. Next: Studio Play, rotate on touch, check XP and Leave, test with two players.

## 2026-12-26 Responsive construction UI
- Done: responsive picker, task HUD, menu spacing, bag and end-of-round controls. Luau compilation and ten layout calculations passed.
- Changed: VyberClient, HudClient, MenuClient, BatohClient, KonecClient, README_FOR_CLAUDE
- Studio: no
- Not tested / next: sync the five LocalScripts, check Play on desktop and phone, then test room creation with two players.
