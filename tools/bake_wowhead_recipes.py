#!/usr/bin/env python3
"""Build Wowhead's current recipe reagents into HCraft's data.

    python3 tools/bake_wowhead_recipes.py tools/out/wowhead_recipes_<date>.txt --read <date>

For a hotfix that changes recipes when nobody can read them in game (the December 8, 2026 one
made many reputation recipes cheaper to craft). Wowhead refuses plain downloads, so the input is
read in a browser from its spell tooltips (nether.wowhead.com/forever/tooltip/spell/<spellID>)
and compared there with the built-in data; only the recipes that differ are written down:

    RECIPES <count> ENTRIES <reagent entries> CHECK <sum of itemID * count>
    <spellID>:<itemID>*<count>,<itemID>*<count>,...
    NAMES <count>
    <itemID>|<name>                 (reagents the built-in data has no name for)

Each built-in recipe (Recipes.lua, the generated block) whose spell is listed and whose reagents
differ gets Wowhead's reagents, src "wowhead" and t = the read date, so it counts as read after
the recipe change (ns.Data.RECIPES_CHANGED_AT) and beats readings from before it. In game, a
recipe read again after login still replaces it. A later bake from saved data
(tools/bake_saved_data.py) replaces it too.
"""
import argparse
import calendar
import datetime
import pathlib
import re
import sys

sys.path.insert(0, str(pathlib.Path(__file__).resolve().parent))
import bake_saved_data as bake  # noqa: E402


def parse(path):
    lines = [l.strip() for l in pathlib.Path(path).read_text(encoding="utf-8").splitlines() if l.strip()]
    head = re.match(r"RECIPES (\d+) ENTRIES (\d+) CHECK (\d+)$", lines[0])
    if not head:
        sys.exit("the first line should be: RECIPES <n> ENTRIES <n> CHECK <n>")
    recipes, names, entries, check = {}, {}, 0, 0
    i = 1
    while i < len(lines) and not lines[i].startswith("NAMES"):
        spell, rest = lines[i].split(":", 1)
        pairs = []
        for part in rest.split(","):
            item, count = part.split("*")
            pairs.append((int(item), int(count)))
            entries += 1
            check += int(item) * int(count)
        recipes[int(spell)] = pairs
        i += 1
    for line in lines[i + 1:]:
        item, name = line.split("|", 1)
        names[int(item)] = name
    want = tuple(int(x) for x in head.groups())
    if (len(recipes), entries, check) != want:
        sys.exit(f"the file doesn't add up: {len(recipes)} recipes, {entries} entries, check {check}; "
                 f"its first line says {want[0]}, {want[1]}, {want[2]}")
    return recipes, names


def first_note(path):
    """The generated block's first comment, without the closing sentence."""
    text = path.read_text(encoding="utf-8")
    start = text.index(bake.BEGIN) + len(bake.BEGIN)
    line = text[start:].lstrip("\n").split("\n", 1)[0]
    return re.sub(r"^-- ", "", line).replace(" Don't edit by hand: re-run the script.", "").rstrip(".")


def main(argv=None):
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument("file", help="the recipes read from Wowhead (format above)")
    ap.add_argument("--read", required=True, help="the day it was read from Wowhead, YYYY-MM-DD (UTC)")
    ap.add_argument("--data", help="the addon's Data folder (default: HCraft/Data in this repo)")
    ap.add_argument("--dry-run", action="store_true", help="only say what would change")
    args = ap.parse_args(argv)
    data_dir = pathlib.Path(args.data) if args.data else bake.DATA
    day = datetime.date.fromisoformat(args.read)
    t = calendar.timegm(day.timetuple())
    recipes, extra_names = parse(args.file)

    recipes_lua = data_dir / "Recipes.lua"
    old = bake.existing_block(recipes_lua)
    details = dict(old.get("RecipeDetails") or {})
    by_spell = {int(info["spellID"]): key for key, info in details.items() if info.get("spellID")}
    names = {}
    for info in details.values():
        for r in info.get("reagents") or []:
            if r.get("id") and r.get("name") and r["name"] != "?":
                names[int(r["id"])] = r["name"]
    names.update(extra_names)

    updated, same, unknown = [], [], []
    for spell, pairs in sorted(recipes.items()):
        key = by_spell.get(spell)
        if not key:
            unknown.append(spell)
            continue
        info = details[key]
        before = sorted((int(r["id"]), int(r["n"])) for r in info.get("reagents") or [])
        if before == sorted(pairs):
            same.append(key)
            continue
        missing = [item for item, _ in pairs if item not in names]
        if missing:
            sys.exit(f"{key}: no name for reagent {', '.join(map(str, missing))}; add it under NAMES")
        new = dict(info)
        new["reagents"] = [{"id": item, "n": count, "name": names[item]} for item, count in pairs]
        new["src"] = "wowhead"
        new["t"] = t
        details[key] = new
        updated.append(key)

    # reagents the game hadn't named when they were read: the names are known now
    named = 0
    for key, info in details.items():
        if not any(not r.get("name") or r.get("name") == "?" for r in info.get("reagents") or []):
            continue
        reagents = []
        for r in info["reagents"]:
            if (not r.get("name") or r["name"] == "?") and int(r["id"]) in names:
                r = dict(r, name=names[int(r["id"])])
                named += 1
            reagents.append(r)
        details[key] = dict(info, reagents=reagents)

    note = f"{first_note(recipes_lua)}; {day.isoformat()}: {len(updated)} recipes' reagents from Wowhead"
    if not args.dry_run and (updated or named):
        body = bake.render_recipes(old.get("RecipeVendorScan") or {}, details, old.get("RecipeBuild"), note)
        bake.replace_block(recipes_lua, body)
    print(f"{len(updated)} recipes updated, {len(same)} already the same, {len(unknown)} unknown spells, "
          f"{named} reagent names filled in" + (" (dry run)" if args.dry_run else ""))
    for spell in unknown:
        print(f"  unknown spell: {spell}")


if __name__ == "__main__":
    main()
