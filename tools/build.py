"""Packs the mods. Needs Python 3.10+ and nothing else.

    python tools/build.py                        dist/<mod>-<version>.zip, ready to unpack into ue4ss/Mods
    python tools/build.py --workshop "1.0.3: …"  also dist/workshop/<mod>/, ready for SteamCMD, with this change note

Only the owner of a Workshop item can update it. To publish a copy of your own, change its "id" in workshop/items.json
to "0": SteamCMD then makes a new item and writes its number into the .vdf file.
"""
import argparse
import json
import shutil
import zipfile
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
DIST = ROOT / "dist"
APP = "3797790"  # Abyssal Lapidary
# What the mods and the player leave in a mod's folder. None of it belongs into a release.
LEFT_BY_USE = ("settings.txt", "lent.txt", "enabled.txt", "icons/cut-*")


def files_of(name: str) -> list[Path]:
    folder = ROOT / "mods" / name
    return [f for f in sorted(folder.rglob("*")) if f.is_file() and not any(f.relative_to(folder).match(p) for p in LEFT_BY_USE)]


def pack(name: str, version: str) -> Path:
    target = DIST / f"{name}-{version}.zip"
    with zipfile.ZipFile(target, "w", zipfile.ZIP_DEFLATED) as z:
        for file in files_of(name):
            z.write(file, file.relative_to(ROOT / "mods"))
    return target


def workshop(name: str, item: dict, note: str) -> Path:
    source, target = ROOT / "workshop" / name, DIST / "workshop" / name
    if target.exists():
        shutil.rmtree(target)
    mods = target / "content" / "ue4ss" / "Mods"
    for file in files_of(name):
        copy = mods / file.relative_to(ROOT / "mods")
        copy.parent.mkdir(parents=True, exist_ok=True)
        shutil.copy(file, copy)
    (mods / "mods.txt").write_text(f"{name} : 1\n", encoding="utf-8")
    shutil.copy(source / "preview.jpg", target)
    description = (source / "description.txt").read_text(encoding="utf-8")
    fields = {
        "appid": APP,
        "publishedfileid": item["id"],
        "contentfolder": str(target / "content"),
        "previewfile": str(target / "preview.jpg"),
        "visibility": "0" if item["id"] != "0" else "2",  # a new item starts hidden
        "title": item["title"],
        "description": description,
        "changenote": note,
    }
    for key, value in fields.items():
        if '"' in value:
            raise SystemExit(f'{name}: SteamCMD cannot read a " in "{key}"')
    vdf = target / f"{name}.vdf"
    vdf.write_text('"workshopitem"\n{\n' + "".join(f'\t"{k}"\t"{v}"\n' for k, v in fields.items()) + "}\n", encoding="utf-8")
    return vdf


def main() -> None:
    parser = argparse.ArgumentParser(description="Packs the mods.")
    parser.add_argument("--workshop", metavar="NOTE", help="also prepare the Workshop upload, with this change note")
    note = parser.parse_args().workshop
    DIST.mkdir(exist_ok=True)
    items = json.loads((ROOT / "workshop" / "items.json").read_text(encoding="utf-8"))
    for name, item in items.items():
        version = json.loads((ROOT / "mods" / name / "mod.json").read_text(encoding="utf-8"))["version"]
        code = (ROOT / "mods" / name / "Scripts" / "main.lua").read_text(encoding="utf-8")
        if f'local VERSION = "{version}"' not in code or not code.startswith(f"-- {name} {version} "):
            raise SystemExit(f"{name}: mod.json, the first line of Scripts/main.lua and VERSION in it must name the same version")
        print(pack(name, version))
        if note:
            print(f'steamcmd +login <account> +workshop_build_item "{workshop(name, item, note)}" +quit')


if __name__ == "__main__":
    main()
