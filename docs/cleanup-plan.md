# Clean-up plan

From a full review of the code on 28 December 2026. The bugs it found are fixed in GemGrid 1.0.3 and MeleeStones 1.0.2. What is left is mostly structure: the code grew over many quick versions, and it shows. Each step below can be released on its own.

Limits that any change has to respect:
- `mods/` is exactly what gets installed, and each mod is installed without the other.
- Some players run the mods through WorkshopLoader, which loads every `Scripts/main.lua` into one shared Lua state. So: no global names, and no `require`. Load other files with `dofile(FOLDER .. "/Scripts/name.lua")`, each returning a table or function.
- Lua allows 200 local names at the top of a file. GemGrid is at about 158.

## 1. Remove what is unused, merge what is done twice
- Unused in MeleeStones: `caption`, `textButton`, `resize`, `fitting`, `ADVANCE`, `VISIBLE`, `GREY`, `CENTER`. In GemGrid: `CENTER`, `ui-glow.png`.
- `gemId` and `guidText` are the same function (both mods). `mineralColour` and `mineralName` make the same two calls.
- What a cut is: by the game's own name for it (`cutOf`), and also by taking English text apart (`describe`, `stock`). Only the first is right. Grouping and filters go by the text on the screen, so two cuts with the same translation would become one.
- Is a gem in hand: `heldSigns` and `hold` in GemGrid, `signs` and `watch` in MeleeStones.
- Is it on the screen: only GemGrid's `onScreen` looks at WidgetSwitcher pages.
- `close(owner)` overwrites its argument, `drag(bench)` ignores it.
- White is the last colour in GemGrid and the first in MeleeStones.

## 2. Share the common parts
About 31% of MeleeStones and 21% of GemGrid are identical blocks. Aim for `main.lua` (start and loop), `config.lua`, `game.lua` (names and lookups in the game), `panel.lua` (widgets), and the feature itself. `game.lua` and `panel.lua` are the same file in both mods, with a test that fails when they differ.

## 3. Name the magic values, in `config.lua`
Most needed first: all times and delays; the preview shift (620, 372) and the panel margin (34); the tile step (97) in MeleeStones; the offsets of the tab that GemGrid gives to MeleeStones (12, 46, 30, 56); one palette instead of 41 `rgba(...)` in the code; text height (1.95); the hue limits of the colour families; UMG's numbers for alignment and overflow. Fine as they are: the names with long GUIDs at the top, `GEMS = 3`, `PLACES`, positions that are used once.

## 4. Draw all pictures of cuts
GemGrid ships pictures of 25 of the game's 54 cuts, those that happened to be at hand, with a size typed in beside each (`CUTS`). The others are drawn when first needed. Draw all of them, and drop the table and the 100 files:
- show every gem at once with a neutral picture, and swap in the drawn one when it is ready (about 0.06 s of work per cut, spread over frames);
- put a version of the drawing into the file names, so that old pictures are not kept after `drawer.lua` changes;
- take the size from the volume of the shape and not from the weight, which depends on the mineral.

To be tried in the game: the first start with no pictures, a folder that cannot be written, Steam's "verify files".

Worth one experiment first: each cut's asset has a `FacetReferenceMesh`. If its corners can be read with `GetSectionFromStaticMesh`, pictures would not depend on the player's own gems.

## 5. Take the longest functions apart
`layout` (79 lines), `make` (79), `buildPanel` (71), `tick` (69). Keep what is in the hand apart from the widgets in `S`. Break up lines over 120 characters.

## 6. Speed with very many gems
`point()` asks every tile whether the mouse is on it, 25 times a second: 10,000 calls a second with 500 gems. Work out the tile from the mouse and the scroll position.
