# Contributing

## What is where

| Folder | What it holds |
|---|---|
| `mods/` | The mods exactly as they are installed. Edit these. |
| `tests/` | A stand-in for the game, and tests that run the mods in it |
| `workshop/` | Text and picture of each Workshop page |
| `tools/build.py` | Packs the mods for release |

In each mod's `Scripts` folder:

| File | What it holds |
|---|---|
| `main.lua` | The feature itself, its start and its loop |
| `game.lua` | Names and lookups in the game, safe calls, the log, shared variables. The same file in both mods |
| `panel.lua` | The widgets. The same file in both mods |
| `drawer.lua` | GemGrid only: draws pictures of cuts it has not seen before |

Each mod is installed without the other, so both have a copy of the two shared files. Edit one, copy it to the other mod, and try both; a test fails when they differ. `main.lua` loads them with `dofile` and passes in what is its own, such as its name. The two mods talk only through UE4SS shared variables (`GemGrid.*`, `MeleeStones.*`), so that each works without the other.

## Trying a change

```
pip install lupa
python tests/run_tests.py
```

`tests/test_*.lua` holds small tests, each starting with `---- test: what it shows` and each run in a game of its own. `helpers.lua` has what they share. Any line in the log that is not usual fails a test, unless it says `expect_log("...")`, because the mods catch most errors and only write them down.

The tests do not need the game, but they only know what the stand-in knows. Please also try your change in the game: copy the mod's folder into `GCMC/Binaries/Win64/ue4ss/Mods`, restart, and look for `[GemGrid]` or `[MeleeStones]` in `ue4ss/UE4SS.log`.

## Rules that keep the game from crashing

- Check `alive(object)` before every use of a game object. Calling one that the game has destroyed crashes the whole game, and `pcall` cannot catch that.
- Wrap calls into the game in `try("what", ...)`, so that a game update breaks one feature and not everything.
- Go by the game's internal names (`FacetMethod_RoundBrilliant`), never by the text on the screen. Players use ten languages.
- GemGrid never writes to the save. MeleeStones only adds stones that the game itself could have made, no heavier than `MAX_GRAMS`.

## After a game update

Something the mods look for was probably renamed. Start with the errors in `UE4SS.log`. An object dump (Ctrl+J with the UE4SS keybinds mod on) lists every class, property and function the game has, to compare with the names in the code.

## What is still to be cleaned up

See [docs/cleanup-plan.md](docs/cleanup-plan.md).

## Pull requests

- One change per pull request, saying what you saw before and after, on which game version.
- Add a line to `CHANGELOG.md`. Raise the version in both `mod.json` and `main.lua` if the mod itself changed.
- Add or change a test where you can.
