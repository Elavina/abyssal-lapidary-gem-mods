# Contributing

## What is where

| Folder | What it holds |
|---|---|
| `mods/` | What each mod has of its own |
| `shared/` | Code that goes into the `Scripts` folder of every mod |
| `tests/` | A stand-in for the game, and tests that run the mods in it |
| `workshop/` | Text and picture of each Workshop page |
| `tools/build.py` | Puts the mods together, and packs them for release |
| `.github/workflows/release.yml` | Publishes a mod when its version is raised |

An installed mod has all its code in its `Scripts` folder. In both mods, `main.lua` holds the start and the loop, and these come from `shared/`:

| File | What it holds |
|---|---|
| `game.lua` | Names and lookups in the game, safe calls, the log, shared variables |
| `panel.lua` | The widgets |
| `panel_look.lua` | Colours, sizes, and UMG's numbers, for `panel.lua` |

MeleeStones, each file using only those above it:

| File | What it holds |
|---|---|
| `settings.lua` | What there is to choose from, what the player chose, and `settings.txt` |
| `gemgrid.lua` | What GemGrid says about its tab for the stones |
| `workbench.lua` | The bench in the game: the player, the gem list, what is in hand and in the piece |
| `inventory.lua` | Lends a stone to the inventory and takes it back; `lent.txt` |
| `stock.lua` | What stones can be made of: a gem to copy for each cut, and the minerals |
| `maker.lua` | Makes one stone, step by step |
| `hand.lua` | The stone in hand: picked up, placed or put down, and the next one |
| `layout.lua` | What lies where, in the tab and in the window |
| `window.lua` | The open panel: opens, closes, updates, and does what its buttons say |

GemGrid, also in the order in which they are loaded:

| File | What it holds |
|---|---|
| `settings.lua` | What the player has chosen, kept in `settings.txt` |
| `state.lua` | The state of the open panel: one table that `main.lua` holds and passes on |
| `gems.lua` | What is known about each gem |
| `shape.lua`, `png.lua`, `drawer.lua` | From the shape of a cut to the files of its picture |
| `pictures.lua` | Which cuts have a picture, and drawing the missing ones |
| `pages.lua` | Which page of the game is open, and what is changed on it |
| `picking.lua` | Pointing at gems and clicking on them |
| `controls.lua` | The colours and buttons above the tiles |
| `tiles.lua`, `layout.lua` | Building the tiles, and which goes where |
| `listing.lua` | The gems that the game lists on the open page |
| `tabs.lua` | The tabs, and the room for the page of MeleeStones |
| `window.lua` | Building, opening, closing, size and scrolling of the panel |
| `hand.lua` | What the panel does while something is carried |

Each mod is installed without the other, so `tools/build.py` gives both a copy of the shared files. A change in `shared/` changes both mods: try both. The two mods talk only through UE4SS shared variables (`GemGrid.*`, `MeleeStones.*`), so that each works without the other.

## How the code is written

A file returns a function that takes what the file needs, and returns a table with what it offers:

```lua
return function(game, settings)
  local M = {}

  function M.doSomething()
  end

  return M
end
```

- `main.lua` loads the files with `dofile` and hands each one those it needs. There is no `require` and there are no global names: WorkshopLoader, which some players use, runs all mods in one Lua state. Only `shape.lua` and `png.lua` in GemGrid, which need nothing from the mod, return their table directly.
- What changes while the mod runs belongs to one file. In MeleeStones others read it there (`hand.stone`, `window.panel`), and leave changes to the functions of that file. The exceptions are the settings and `hand.note`, which `window.lua` sets when a button is clicked. In GemGrid nearly everything is about the open panel, so its state is one table, `panel`, which is passed to every function that needs it.
- About 200 lines are a sign that a file does too much. It is a rule of thumb: 250 lines about one thing are fine.
- [StyLua](https://github.com/JohnnyMorganz/StyLua) does the formatting, by the rules in `stylua.toml`: `stylua mods shared tests`. It leaves comments alone; keep them within 120 characters.

## Trying a change

```
pip install lupa
python tests/run_tests.py
```

`tests/test_*.lua` holds small tests, each starting with `---- test: what it shows` and each run in a game of its own. `helpers.lua` has what they share. Any line in the log that is not usual fails a test, unless it says `expect_log("...")`, because the mods catch most errors and only write them down.

CI runs on Linux, but the players are on Windows. When a mod handles files, open pictures in binary mode (`"wb"`), close a file before deleting it, and expect folders such as `D:\游戏`.

The tests do not need the game, but they only know what the stand-in knows. Please also try your change in the game: run `python tools/build.py`, copy the folder `dist/workshop/GemGrid/content/ue4ss/Mods/GemGrid` (or the same with `MeleeStones`) into `GCMC/Binaries/Win64/ue4ss/Mods`, put an empty file called `enabled.txt` into it, restart, and look for `[GemGrid]` or `[MeleeStones]` in `ue4ss/UE4SS.log`.

## Rules that keep the game from crashing

- Check `alive(object)` before every use of a game object. Calling one that the game has destroyed crashes the whole game, and `pcall` cannot catch that.
- Never read a TArray past its length (`#array`): UE4SS then makes the game's own array longer.
- Wrap calls into the game in `try("what", ...)`, so that a game update breaks one feature and not everything.
- Go by the game's internal names (`FacetMethod_RoundBrilliant`), never by the text on the screen. Players use ten languages.
- GemGrid never writes to the save. MeleeStones only adds stones that the game itself could have made, no heavier than `MAX_GRAMS`.

## After a game update

Something the mods look for was probably renamed. Start with the errors in `UE4SS.log`. An object dump (Ctrl+J with the UE4SS keybinds mod on) lists every class, property and function the game has, to compare with the names in the code.

New cuts need no work: GemGrid asks the game for its list of cuts and draws each one from the shape in the game's files (`FacetReferenceMesh`), into `icons/cut-*` on the player's PC. When no cut gets a picture any more and all gems are plain discs, look at `nextCut` and `shapeOf` in its `pictures.lua`.

## What is still to be cleaned up

See [docs/cleanup-plan.md](docs/cleanup-plan.md).

## Pull requests

- One change per pull request, saying what you saw before and after, on which game version.
- If a mod itself changed, add a line to `CHANGELOG.md` under `## GemGrid Unreleased` or `## MeleeStones Unreleased` (add the heading at the top if it is not there). Do not raise the version: that publishes the mod, see [Releasing](#releasing).
- Add or change a test where you can.

## Releasing

Merging a higher version into `main` publishes that mod. Make a small pull request of its own that:

1. raises the version in `mod.json` and in `main.lua` (the first line and `VERSION`),
2. renames the heading in `CHANGELOG.md`, for example from `## GemGrid Unreleased` to `## GemGrid 1.0.4`. The text under it becomes the change note.

On every push to `main`, [release.yml](.github/workflows/release.yml) looks for mods whose version has no tag such as `GemGrid-1.0.4`. It tests and packs them, uploads them to the Workshop, and then makes the tag and a GitHub release with the zip. The Workshop page gets its title, text and picture from `workshop/` at the same time.

If a run fails, choose "Re-run failed jobs" once the cause is fixed. If something else has been merged since, use the newest run of the workflow instead. Should an upload succeed and only the GitHub release fail, a new run uploads the same version once more, which does no harm.

### The Steam login (owner only)

SteamCMD logs in with a saved session and not with a password. The session has to come from the account that owns the Workshop items. Anyone who has it can use that account, so it goes straight into GitHub, never into a chat or into this folder.

Make it in WSL, as the workflow runs on Linux. `gh.exe` is the `gh` that is installed in Windows; on a real Linux, write `gh`. First log in. `ACCOUNT` is the name you sign in to Steam with, not the one that others see. Enter the lines one at a time, or the password prompt takes the next line for the password:

```
sudo apt-get update && sudo apt-get install lib32gcc-s1 curl
ACCOUNT=your_account_name
STEAM=$(mktemp -d)
curl -fsSL https://steamcdn-a.akamaihd.net/client/installer/steamcmd_linux.tar.gz | tar -xz -C "$STEAM"

HOME=$STEAM "$STEAM/steamcmd.sh" +login "$ACCOUNT" +quit    # asks for the password and Steam Guard
HOME=$STEAM "$STEAM/steamcmd.sh" +login "$ACCOUNT" +quit    # must say "Logging in using cached credentials" and ask nothing
```

Only when the second login worked, store the session, in the same terminal. The folder is deleted once GitHub has it:

```
REPO=Elavina/abyssal-lapidary-gem-mods
CONFIG=$STEAM/Steam/config/config.vdf
[ -s "$CONFIG" ] &&
gh.exe secret set STEAM_USERNAME --env steam -R $REPO --body "$ACCOUNT" &&
base64 -w0 "$CONFIG" | gh.exe secret set STEAM_CONFIG_VDF --env steam -R $REPO &&
rm -rf "$STEAM"
```

When a run says that SteamCMD could not log in, do the same again and re-run it. Steam does not say how long a session lasts; reports say about 200 days. Changing the password ends it, and so does "Deauthorize all devices" in Steam's settings, which is also what to do if the secret may have leaked.
