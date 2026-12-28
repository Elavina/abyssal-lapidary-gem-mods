"""Packs the mods. Needs Python 3.10+ and nothing else.

    python tools/build.py    dist/<mod>-<version>.zip, ready to unpack into ue4ss/Mods
                             dist/workshop/<mod>/, ready for SteamCMD, with the change note from CHANGELOG.md

Only the owner of a Workshop item can update it. To publish a copy of your own, change its "id" in workshop/items.json
to "0": SteamCMD then makes a new item and writes its number into the .vdf file.
"""
import json
import re
import shutil
import zipfile
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
DIST = ROOT / "dist"
APP = "3797790"  # Abyssal Lapidary
SHARED = ("game.lua", "panel.lua", "panel_look.lua")  # go from shared/ into every mod
# What the mods and the player leave in a mod's folder. None of it belongs into a release.
LEFT_BY_USE = ("settings.txt", "lent.txt", "enabled.txt", "icons/cut-*")


def files_of(name: str) -> dict[Path, Path]:
    """What a mod consists of: each file's place in ue4ss/Mods, and where it is here."""
    folder = ROOT / "mods" / name
    own = [f for f in folder.rglob("*") if f.is_file() and not any(f.relative_to(folder).match(p) for p in LEFT_BY_USE)]
    files = {f.relative_to(ROOT / "mods"): f for f in own}
    shared = {Path(name, "Scripts", s): ROOT / "shared" / s for s in SHARED}
    for place in files.keys() & shared.keys():
        raise SystemExit(f"mods/{place.as_posix()} would clash with the file of that name in shared/")
    return dict(sorted((files | shared).items()))


def install(name: str, mods: Path) -> None:
    for place, file in files_of(name).items():
        (mods / place).parent.mkdir(parents=True, exist_ok=True)
        shutil.copy(file, mods / place)


def pack(name: str, version: str) -> Path:
    target = DIST / f"{name}-{version}.zip"
    with zipfile.ZipFile(target, "w", zipfile.ZIP_DEFLATED) as z:
        for place, file in files_of(name).items():
            z.write(file, place)
    return target


def note_of(name: str, version: str) -> str:
    """The text under the heading of this version. A heading can name two mods: "GemGrid 1.0.1 and MeleeStones 1.0.1"."""
    changelog = (ROOT / "CHANGELOG.md").read_text(encoding="utf-8")
    for section in re.split(r"^## ", changelog, flags=re.MULTILINE)[1:]:
        heading, _, text = section.partition("\n")
        if f"{name} {version}" in heading.strip().split(" and ") and text.strip():
            return text.strip()
    raise SystemExit(f'CHANGELOG.md has no text under a heading "## {name} {version}"')


def workshop(name: str, version: str, item: dict) -> Path:
    source, target = ROOT / "workshop" / name, DIST / "workshop" / name
    if target.exists():
        shutil.rmtree(target)
    mods = target / "content" / "ue4ss" / "Mods"
    install(name, mods)
    (mods / "mods.txt").write_text(f"{name} : 1\n", encoding="utf-8")
    shutil.copy(source / "preview.jpg", target)
    note = note_of(name, version)
    (target / "note.md").write_text(note + "\n", encoding="utf-8")  # for the GitHub release
    description = (source / "description.txt").read_text(encoding="utf-8")
    fields = {
        "appid": APP,
        "publishedfileid": item["id"],
        "contentfolder": str(target / "content"),
        "previewfile": str(target / "preview.jpg"),
        "visibility": "0" if item["id"] != "0" else "2",  # a new item starts hidden
        "title": item["title"],
        "description": description,
        "changenote": f"{version}\n{note}".replace('"', "'"),
    }
    # SteamCMD knows no escapes in a .vdf file: a backslash is just a backslash, and there is no way to write a "
    for key, value in fields.items():
        if '"' in value:
            raise SystemExit(f'{name}: SteamCMD cannot read a " in "{key}"')
    vdf = target / f"{name}.vdf"
    vdf.write_text('"workshopitem"\n{\n' + "".join(f'\t"{k}"\t"{v}"\n' for k, v in fields.items()) + "}\n", encoding="utf-8")
    return vdf


def main() -> None:
    DIST.mkdir(exist_ok=True)
    items = json.loads((ROOT / "workshop" / "items.json").read_text(encoding="utf-8"))
    for name, item in items.items():
        version = json.loads((ROOT / "mods" / name / "mod.json").read_text(encoding="utf-8"))["version"]
        code = (ROOT / "mods" / name / "Scripts" / "main.lua").read_text(encoding="utf-8")
        if f'local VERSION = "{version}"' not in code or not code.startswith(f"-- {name} {version} "):
            raise SystemExit(f"{name}: mod.json, the first line of Scripts/main.lua and VERSION in it must name the same version")
        print(pack(name, version))
        print(workshop(name, version, item))


if __name__ == "__main__":
    main()
