# Clean-up plan

What could still be better in the code of both mods, and what was left as it is on purpose. It comes from reviews of the whole code in December 2026. No point depends on another, so each can be done and released on its own.

## Limits that any change has to respect

- Each mod is installed without the other. `tools/build.py` puts the files of `shared/` into both.
- Some players run the mods through WorkshopLoader, which loads every `Scripts/main.lua` into one shared Lua state. So: no global names, and no `require`. Load other files with `dofile(FOLDER .. "/Scripts/name.lua")`, as `main.lua` does.

## Left as it is
The files in `shared/` hold what both mods have in common. These parts look as if they could be shared or made simpler too:
- `followMouse` in GemGrid's `picking.lua` asks every tile whether the mouse is on it. Measured in the game with 129 gems: 0.3 ms, 23 times a second. Only worth a change if somebody with thousands of gems notices it.
- What becomes of the thing in hand: only the signs of it are shared (`heldSigns`). `hand.lua` decides in GemGrid how wide the panel is, and in MeleeStones whether a stone was placed; one function for both would not be simpler.
- White is the last colour in GemGrid and the first in MeleeStones: for the owner to decide.
- MeleeStones' `stock` still goes by the English name of a gem when its shape does not say which cut it is.
- Loading and saving `settings.txt` is nearly the same in both, but which values are allowed is each mod's own.

## Still to be done, or to be tried
- The tests do not notice when: a panel is wrong on a screen that is not 1080 high (`place`, `pageScale`); `heldSigns` ignores the picture; `findBench` ignores whether the bench is visible; pictures are loaded again each time.
- Nor do they notice when: closing GemGrid's panel leaves the game's preview moved aside or open; MeleeStones' `sweep` no longer checks that a stone is paste; what is known of the inventory is kept over a level change.
- The guard on the filter by cut in GemGrid (`currentCut` in `gems.lua`) has no test: a filter on "Emerald III" (the game's own name: `Emerald`) has to stay when another cut that is written "Emerald" arrives.
- A gem without a shape joins the wrong cut when what is written in its name is the game's own name of another cut.
- Drawing pauses after a number of facets, whatever their size: cuts with few large ones (PointCut, French, TableCut) take 5 to 7 ms in one step.
- The game's preview may blink when the tile under the mouse is swapped for one with its picture.
- No test covers how large a gem without a shape is shown (`DENSITY`, the length of its cut), the largest size on a tile, nor the mark of the selected gem after its tile was swapped.
- Sizes on the tiles come from each gem's own shape. Only a gem without one is estimated from weight and cut, up to a fifth off, as weight per volume differs between gems. Still to be seen in the game: whether the auction's lots have shapes.
- Still to be tried in the game: Steam's "verify files" with the drawn pictures in the folder.
