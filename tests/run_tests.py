"""Runs the mods against a stand-in for the game. Needs Python 3.10+ and `pip install lupa` (Lua inside Python). The game is not needed.

    python tests/run_tests.py            all tests
    python tests/run_tests.py gemgrid    only tests with this in their name
"""
import re
import sys
import tempfile
from pathlib import Path

from lupa.lua54 import LuaError, LuaRuntime

TESTS = Path(__file__).resolve().parent
ROOT = TESTS.parent
sys.path.insert(0, str(ROOT / "tools"))
from build import files_of, install  # noqa: E402


def check_syntax() -> list[str]:
    compile_ = LuaRuntime().eval("function(s, name) local f, e = load(s, name); return e end")
    files = {f for mod in (ROOT / "mods").iterdir() for f in files_of(mod.name).values() if f.suffix == ".lua"}
    errors = [compile_(f.read_text(encoding="utf-8"), f"@{f.relative_to(ROOT).as_posix()}") for f in sorted(files)]
    return [e for e in errors if e]


def name_sources(error: str) -> str:
    """Names the files here instead of their copies in the temporary folder."""
    def source(m: re.Match) -> str:
        place = Path(m[1])
        return files_of(place.parts[0]).get(place, ROOT / place).relative_to(ROOT).as_posix()

    return re.sub(r"\S*?(\w+/Scripts/\w+\.lua)", source, error)


def sections(text: str) -> list[tuple[str, str, int]]:
    """Splits a test file at its lines starting with "---- ": (title, text, number of the first line)."""
    found, title, lines, first = [], "head", [], 1
    for number, line in enumerate(text.split("\n"), 1):
        if line.startswith("---- "):
            found.append((title, "\n".join(lines), first))
            title, lines, first = line[5:].strip(), [], number + 1
        else:
            lines.append(line)
    found.append((title, "\n".join(lines), first))
    return found


def run(test: Path, mods: list[str], before: str, shared: tuple[str, int], body: tuple[str, int]) -> str | None:
    """Runs one test in a game of its own. Returns what went wrong, or None."""
    with tempfile.TemporaryDirectory() as folder:
        for name in set(mods):
            install(name, Path(folder))
        # (name in messages, first line there, code)
        parts = [
            ("setup", 1, f"MODS = [[{Path(folder).as_posix()}/]]; FIXTURES = [[{(TESTS / 'fixtures').as_posix()}/]]"),
            ("standin.lua", 1, (TESTS / "standin.lua").read_text(encoding="utf-8")),
            ("before", 1, before),
            ("start", 1, "\n".join(f"dofile(MODS .. '{name}/Scripts/main.lua')" for name in mods)),
            ("helpers.lua", 1, (TESTS / "helpers.lua").read_text(encoding="utf-8")),
            (test.name, shared[1], shared[0]),
            (test.name, body[1], body[0]),
            ("helpers.lua", 1, "check_log()"),
        ]
        code, places = "", []  # places: (line in the whole, name, line there)
        for name, first, text in parts:
            places.append((code.count("\n") + 1, name, first))
            code += text + "\n"

        lua = LuaRuntime(encoding="utf-8")
        lua.execute("io.write = function() end")
        call = lua.eval(
            "function(s) local f, e = load(s, '=test'); if not f then return e end"
            " local ok, t = xpcall(f, debug.traceback); if not ok then return t end end"
        )
        try:
            error = call(code)
        except LuaError as e:
            error = str(e)
        if error is not None:
            crash = next((s.strip() for s in (lua.globals().LOG or {}).values() if "ERROR" in s), "")
            error = error if crash in error else f"{error}\n{crash}"
        del call, lua  # closes files a test left open; Windows cannot delete open files
    if error is None:
        return None

    def line(m: re.Match) -> str:
        start, name, first = max(p for p in places if p[0] <= int(m[1]))
        return f"{name}:{int(m[1]) - start + first}:"

    return name_sources(re.sub(r"\btest:(\d+):", line, str(error)))


def main() -> int:
    wanted = sys.argv[1] if len(sys.argv) > 1 else ""
    failed = 0
    for error in check_syntax():
        print("SYNTAX", error)
        failed += 1
    for test in sorted(TESTS.glob("test_*.lua")):
        if wanted not in test.name:
            continue
        parts = sections(test.read_text(encoding="utf-8"))
        mods = re.search(r"^-- mods: (.+)$", parts[0][1], re.M)[1].split()
        before = next((t for title, t, _ in parts if title == "before the mods start"), "")
        shared = next(((t, n) for title, t, n in parts if title == "shared"), ("", 1))
        for title, text, first in parts:
            if not title.startswith("test"):
                continue
            error = run(test, mods, before, shared, (text, first))
            print("ok    " if error is None else "FAILED", test.name, title.removeprefix("test").strip(": "))
            if error:
                print("   ", error.replace("\n", "\n    "))
                failed += 1
    return 1 if failed else 0


if __name__ == "__main__":
    sys.exit(main())
