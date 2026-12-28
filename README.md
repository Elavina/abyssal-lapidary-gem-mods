# GemGrid and MeleeStones

Two mods for the Jewellery Bench in [Abyssal Lapidary](https://store.steampowered.com/app/3797790/), by Elavina.

| | |
|---|---|
| <img src="workshop/GemGrid/preview.jpg" width="340" alt="A grid of gem pictures with colour, cut and sorting filters"> | <img src="workshop/MeleeStones/preview.jpg" width="340" alt="A ring set with many small stones"> |
| **GemGrid** shows your faceted gems as pictures, by colour, cut and size, instead of a long text list. [Workshop page](https://steamcommunity.com/sharedfiles/filedetails/?id=3864389930) | **MeleeStones** gives you small, free paste stones for pavé work. [Workshop page](https://steamcommunity.com/sharedfiles/filedetails/?id=3864390352) |

They work on their own. With both installed, the paste stones become a tab in GemGrid's panel.

## Installing

Easiest: subscribe on the Workshop and import with [Abyssal Lapidary Mods Manager](https://steamcommunity.com/sharedfiles/filedetails/?id=3860996238).

By hand:
1. Install [UE4SS](https://github.com/UE4SS-RE/RE-UE4SS) 4.0.0.
2. Unpack the zip of each mod you want from [Releases](https://github.com/Elavina/abyssal-lapidary-gem-mods/releases) into `GCMC/Binaries/Win64/ue4ss/Mods`. The folders in this repository are not complete mods; `python tools/build.py` makes the same zips in `dist/`.
3. Put an empty file called `enabled.txt` into each unpacked folder, then restart the game.

## Your save

GemGrid only changes what you see. MeleeStones adds ordinary paste stones, the kind the game makes itself, and nothing in the save refers to the mod. As with any mod, back up your saves first.

## If I'm not around

I made these for my own shop and may not keep up with every game update. If something is broken and I don't answer, the MIT License lets you fork this, fix it and publish your own version. Please keep the licence notices.

Pull requests are welcome too: see [CONTRIBUTING.md](CONTRIBUTING.md).

## Credits

Written with the help of AI (Claude). Parts of the panel code come from FacetPlanner in [abyssal-lapidary-mods](https://github.com/lantijungh/abyssal-lapidary-mods) by Lanti and contributors (MIT). Unofficial, and not connected with the makers of the game.
