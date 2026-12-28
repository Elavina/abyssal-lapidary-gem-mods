# Clean-up plan

From a full review of the code on 28 December 2026. The bugs it found are fixed in GemGrid 1.0.3 and MeleeStones 1.0.2. What is left is mostly structure: the code grew over many quick versions, and it shows. Each step below can be released on its own.

Limits that any change has to respect:
- Each mod is installed without the other. `tools/build.py` puts the files of `shared/` into both.
- Some players run the mods through WorkshopLoader, which loads every `Scripts/main.lua` into one shared Lua state. So: no global names, and no `require`. Load other files with `dofile(FOLDER .. "/Scripts/name.lua")`, each returning a table or function.
- Lua allows 200 local names at the top of a file. GemGrid is at about 125.

## 2. Share the common parts: what is left
`shared/game.lua` and `shared/panel.lua` hold what both mods have in common. Left as it was:
- What becomes of the thing in hand: only the signs of it are shared (`heldSigns`). `hold` in GemGrid decides how wide the panel is, `watch` in MeleeStones whether a stone was placed; one function for both would not be simpler.
- White is the last colour in GemGrid and the first in MeleeStones: for the owner to decide.
- MeleeStones' `stock` still goes by the English name of a gem when its shape does not say which cut it is.
- Loading and saving `settings.txt` is nearly the same in both; best shared together with `config.lua` (step 3).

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

## Found in reviews
- The tests do not notice when: a panel is wrong on a screen that is not 1080 high (`place`, `pageScale`); `heldSigns` ignores the picture; `findBench` ignores whether the bench is visible; pictures are loaded again each time.
- The guard on `cutFilter` in `learn` has no test: a filter on "Emerald III" (the game's own name: `Emerald`) has to stay when another cut that is written "Emerald" arrives.
- A gem without a shape joins the wrong cut when what is written in its name is the game's own name of another cut.
- Releasing: a backslash in a change note, such as in `D:\游戏`, may be read as an escape in the `.vdf` file. And when SteamCMD cannot load that file, `release.yml` says that the login failed.
- `files_of` in `tools/build.py` should refuse a `Scripts/game.lua` or `panel.lua` of a mod's own, and the build should fail when a shared file is missing.
- `run_tests.py` could print the mod's own ERROR line when a test fails.
- CONTRIBUTING.md: "Trying a change" should mention `enabled.txt`, and the rules against crashes should say never to read a TArray past its length, as UE4SS then makes the game's array longer.
