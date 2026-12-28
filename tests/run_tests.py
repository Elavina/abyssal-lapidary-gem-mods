"""Runs the mods against a stand-in for the game. Needs Python 3.10+ and `pip install lupa` (Lua inside Python). The game is not needed.

    python tests/run_tests.py            all tests
    python tests/run_tests.py gemgrid    only tests with this in their name
"""
import re
import shutil
import sys
import tempfile
from pathlib import Path

from lupa.lua54 import LuaError, LuaRuntime

TESTS = Path(__file__).resolve().parent
MODS = TESTS.parent / "mods"


def check_syntax() -> list[str]:
    compile_ = LuaRuntime().eval("function(s, name) local f, e = load(s, name); return e end")
    errors = [compile_(p.read_text(encoding="utf-8"), f"@{p.relative_to(MODS)}") for p in sorted(MODS.rglob("*.lua"))]
    return [e for e in errors if e]


def run(test: Path) -> str | None:
    """Returns what went wrong, or None."""
    text = test.read_text(encoding="utf-8")
    mods = re.search(r"^-- mods: (.+)$", text, re.M)[1].split()
    head, body = text.split("---- test\n", 1)
    before = head.split("---- before the mods start\n", 1)[1] if "---- before" in head else ""
    with tempfile.TemporaryDirectory() as folder:
        # a copy, as the mods write their settings and new pictures beside themselves
        for name in set(mods):
            shutil.copytree(MODS / name, Path(folder) / name)
        parts = [
            f"MODS = [[{Path(folder).as_posix()}/]]; FIXTURES = [[{(TESTS / 'fixtures').as_posix()}/]]",
            (TESTS / "standin.lua").read_text(encoding="utf-8"),
            before,
            "\n".join(f"dofile(MODS .. '{name}/Scripts/main.lua')" for name in mods),
            (TESTS / "helpers.lua").read_text(encoding="utf-8"),
        ]
        ahead = "\n".join(parts) + "\n"
        shift = ahead.count("\n") - head.count("\n") - 1  # so that errors name the line in the test file

        lua = LuaRuntime(encoding="utf-8")
        lua.execute("io.write = function() end")
        call = lua.eval(
            "function(s) local f, e = load(s, '=test'); if not f then return e end"
            " local ok, t = xpcall(f, debug.traceback); if not ok then return t end end"
        )
        try:
            error = call(ahead + body)
        except LuaError as e:
            error = str(e)
    if error is None:
        return None

    def line(m: re.Match) -> str:
        n = int(m[1]) - shift
        return f"{test.name}:{n}:" if n > 0 else "standin.lua or helpers.lua:"

    return re.sub(r"\btest:(\d+):", line, str(error))


def main() -> int:
    wanted = sys.argv[1] if len(sys.argv) > 1 else ""
    failed = 0
    for error in check_syntax():
        print("SYNTAX", error)
        failed += 1
    for test in sorted(TESTS.glob("test_*.lua")):
        if wanted not in test.name:
            continue
        error = run(test)
        print("ok    " if error is None else "FAILED", test.name)
        if error:
            print("   ", error.replace("\n", "\n    "))
            failed += 1
    return 1 if failed else 0


if __name__ == "__main__":
    sys.exit(main())
