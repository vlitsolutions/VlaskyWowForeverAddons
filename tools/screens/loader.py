"""Load HCraft into the test mock with the screenshot instrumentation (pre.lua)."""
import pathlib
import re

from lupa import lua51

ROOT = pathlib.Path(__file__).resolve().parents[2]
ADDON = "HCraft"
TEST_DIR = ROOT / "tools" / "test"
HERE = pathlib.Path(__file__).resolve().parent


def toc_files(toc_path):
    files = []
    for raw in toc_path.read_text(encoding="utf-8").splitlines():
        line = raw.strip()
        if not line or line.startswith("#"):
            continue
        files.append(re.sub(r"\s*\[[^\]]*\]", "", line).replace("\\", "/"))
    return files


def load(measure, faction="Alliance", locale="enUS"):
    """A Lua runtime with the mock, the instrumentation and the addon loaded (not logged in yet)."""
    lua = lua51.LuaRuntime(unpack_returned_tuples=True)
    run = lua.eval(
        "function(code, name, addon, ns) "
        "local f, err = loadstring(code, '@' .. name) "
        "if not f then error(err) end "
        "return f(addon, ns) end"
    )
    lua.execute((TEST_DIR / "wow_mock.lua").read_text(encoding="utf-8"))
    mock = lua.globals().__mock
    mock.faction = faction
    mock.locale = locale  # the client language (Locales/*.lua)
    mock.templates = False  # draw our own widget skins (the client's templates aren't in the mock)
    lua.globals().__measure = measure
    run((HERE / "pre.lua").read_text(encoding="utf-8"), "pre.lua", ADDON, None)
    ns = lua.table()
    lua.globals().__ns = ns
    for rel in toc_files(ROOT / ADDON / f"{ADDON}.toc"):
        run((ROOT / ADDON / rel).read_text(encoding="utf-8"), f"{ADDON}/{rel}", ADDON, ns)
    return lua, run
