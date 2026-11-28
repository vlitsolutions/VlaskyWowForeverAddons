#!/usr/bin/env python3
"""Run HCraft's Lua code outside the game: Lua 5.1 (via lupa) + a WoW API mock.

    pip install lupa
    python3 tools/test/run_tests.py            # full matrix
    python3 tools/test/run_tests.py -v         # also print the addon's chat output

Each run loads every file listed in the addon's .toc, in order, the way the client
does (each file gets the addon name and a shared namespace table as `...`), then
runs tests.lua. The matrix covers both factions, with and without Blizzard
templates. A run fails on the first failed check or on any global the addon
leaks outside the allowed list.
"""
import pathlib
import re
import sys

from lupa import lua51

ROOT = pathlib.Path(__file__).resolve().parents[2]
ADDON = "HCraft"
ADDON_DIR = ROOT / ADDON
TEST_DIR = pathlib.Path(__file__).resolve().parent

# globals the addon is allowed to create
ALLOWED_GLOBALS = re.compile(
    r"^(HCraft\w*|SLASH_HCRAFT\d+)$"
)
# client languages with a translation (Locales/*.lua); esMX uses the esES file
LOCALES = ("deDE", "frFR", "esES", "esMX", "ruRU")

# globals the test scenario itself creates
TEST_GLOBALS = re.compile(r"^(AuctionHouseFrame\w*|TestAH\w*)$")


def toc_files(toc_path):
    files = []
    for raw in toc_path.read_text(encoding="utf-8").splitlines():
        line = raw.strip()
        if not line or line.startswith("#"):
            continue
        line = re.sub(r"\s*\[[^\]]*\]", "", line)  # inline load conditions
        files.append(line.replace("\\", "/"))
    return files


def run(faction, templates, verbose, locale="enUS", script="tests.lua"):
    lua = lua51.LuaRuntime(unpack_returned_tuples=True)
    load = lua.eval(
        "function(code, name, addon, ns) "
        "local f, err = loadstring(code, '@' .. name) "
        "if not f then error(err) end "
        "return f(addon, ns) end"
    )
    lua.execute((TEST_DIR / "wow_mock.lua").read_text(encoding="utf-8"))
    mock = lua.globals().__mock
    mock.faction = faction
    mock.templates = templates
    mock.locale = locale
    before = set(lua.eval("function() local t = {} for k in pairs(_G) do t[#t+1] = k end return t end")().values())
    ns = lua.table()
    lua.globals().__ns = ns
    try:
        for rel in toc_files(ADDON_DIR / f"{ADDON}.toc"):
            path = ADDON_DIR / rel
            load(path.read_text(encoding="utf-8"), f"{ADDON}/{rel}", ADDON, ns)
        load((TEST_DIR / script).read_text(encoding="utf-8"), script, ADDON, ns)
    finally:
        printed = list(mock.printed.values())
        if verbose:
            for line in printed:
                print("   ", line)
    after = set(lua.eval("function() local t = {} for k in pairs(_G) do t[#t+1] = k end return t end")().values())
    leaked = sorted(
        str(k) for k in after - before
        if not ALLOWED_GLOBALS.match(str(k)) and not TEST_GLOBALS.match(str(k)) and not str(k).startswith("__")
    )
    if leaked:
        raise AssertionError("addon leaked globals: " + ", ".join(leaked))
    return printed[-1] if printed else ""


def main():
    verbose = "-v" in sys.argv
    failures = 0
    runs = [(faction, templates, "enUS", "tests.lua") for faction in ("Alliance", "Horde") for templates in (False, True)]
    # translated clients: the interface in their language, game data matched by ID
    runs += [("Alliance", True, loc, "tests_locale.lua") for loc in LOCALES] + [("Horde", True, "deDE", "tests_locale.lua")]
    for faction, templates, locale, script in runs:
        label = f"{faction:8} templates={'on ' if templates else 'off'}" + (f" {locale}" if locale != "enUS" else "")
        try:
            result = run(faction, templates, verbose, locale, script)
            print(f"PASS  {label}  {result}")
        except Exception as exc:  # lupa raises LuaError with the Lua traceback text
            failures += 1
            print(f"FAIL  {label}\n{exc}\n", file=sys.stderr)
    return 1 if failures else 0


if __name__ == "__main__":
    sys.exit(main())
