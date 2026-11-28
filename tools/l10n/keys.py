"""The translation keys HCraft uses: every L["..."] in its Lua code, plus the names it looks up
with L[variable] (professions, tiers, goods, item kinds, continents, standings).

    python3 tools/l10n/keys.py            # print them, one per line
    python3 tools/l10n/keys.py --check    # list keys in Locales/*.lua that the code no longer uses

Keys are kept exactly as written in the Lua source (escapes included), so a key and its
translation can be copied into a locale file as they are.
"""
import pathlib, re, sys

ROOT = pathlib.Path(__file__).resolve().parents[2]
ADDON = ROOT / "HCraft"
KEY = re.compile(r'L\["((?:[^"\\]|\\.)*)"\]')

# Looked up as L[name]: keep in step with the data and UI tables they come from.
DYNAMIC = [
    # professions (ns.Data.PROFESSIONS)
    "Alchemy", "Blacksmithing", "Enchanting", "Engineering", "Leatherworking", "Tailoring", "Cooking",
    # writ tiers, crate tiers
    "Apprentice", "Journeyman", "Expert", "Artisan",
    # continents (writ zones)
    "Kalimdor", "Eastern Kingdoms", "Unknown zone",
    # crate goods
    "Herbs", "Ore", "Ingots", "Textiles", "Fabrics", "Parts", "Curiosities",
    # item kinds for the recipe slot groups
    "Flask", "Elixir", "Potion", "Oil", "Bandage", "Food & Drink", "Scroll", "Explosive", "Bag", "Item Enhancement",
    # standings (only when the client's own word is missing)
    "Hated", "Hostile", "Unfriendly", "Neutral", "Friendly", "Honored", "Revered", "Exalted",
]

def code_keys():
    keys = []
    for path in sorted(ADDON.rglob("*.lua")):
        if path.parent.name == "Locales":
            continue
        for line in path.read_text(encoding="utf-8").split("\n"):
            if line.lstrip().startswith("--"):
                continue
            for m in KEY.finditer(line.split(" -- ")[0]):
                keys.append(m.group(1))
    for k in DYNAMIC:
        keys.append(k)
    seen, out = set(), []
    for k in keys:
        if k not in seen and k != "English text":
            seen.add(k)
            out.append(k)
    return out

def locale_keys(path):
    return [m.group(1) for m in re.finditer(r'^L\["((?:[^"\\]|\\.)*)"\]\s*=', path.read_text(encoding="utf-8"), re.M)]

if __name__ == "__main__":
    keys = code_keys()
    if "--check" in sys.argv:
        used = set(keys)
        bad = 0
        for loc in sorted((ADDON / "Locales").glob("*.lua")):
            for k in locale_keys(loc):
                if k not in used:
                    bad += 1
                    print(f"{loc.name}: unused key {k!r}")
        sys.exit(1 if bad else 0)
    for i, k in enumerate(keys, 1):
        print(f"{i}\t{k}")
