#!/usr/bin/env python3
"""Build in-game scans into HCraft's data, so nobody else has to make them.

    python3 tools/bake_saved_data.py "<WoW>/_forever_/WTF/Account/<account>/SavedVariables/HCraft.lua"

Run it once per WoW patch, after one character has:
  - opened each profession's recipe vendor at the supply camp (the recipe lists, costs, gates
    and item IDs),
  - let the addon read the recipes (it does that by itself after login, or open the vendors /
    the profession windows) for what each recipe makes and its reagents,
  - typed /hcraft save (WoW writes saved data only on reload or logout).

It reads HCraftDB, or VlaskyCommerceDB from a file saved before the rename (sandboxed: the file is
evaluated with no functions available), and
rewrites the generated blocks between the BEGIN/END GENERATED markers in
  HCraft/Data/Recipes.lua - RecipeVendorScan, RecipeDetails, RecipeBuild
  HCraft/Data/Items.lua   - BakedItemIDs (every item ID the client confirmed by name)
What was built in before is kept and merged with the new data (the saved file wins where they
differ), so bakes from several characters add up. --replace starts from nothing instead.
Everything else in those files is left alone. In game, a fresh scan still replaces the built-in
lists, and item IDs are still checked against the client's item names.
"""
import argparse
import datetime
import pathlib
import re
import sys

from lupa import lua51

ROOT = pathlib.Path(__file__).resolve().parents[1]
DATA = ROOT / "HCraft" / "Data"
PREFIXES = ("Pattern: ", "Plans: ", "Formula: ", "Schematic: ", "Recipe: ")
BEGIN = "-- BEGIN GENERATED (tools/bake_saved_data.py)"
END = "-- END GENERATED"


def load_saved(path):
    lua = lua51.LuaRuntime(unpack_returned_tuples=True, register_eval=False)
    loader = lua.eval(
        "function(code) local env = {}; local fn, err = loadstring(code, 'saved'); "
        "if not fn then error(err) end; setfenv(fn, env); fn(); return env end"
    )
    env = loader(pathlib.Path(path).read_text(encoding="utf-8", errors="replace"))
    db = env["HCraftDB"] or env["VlaskyCommerceDB"]  # VlaskyCommerceDB: saved before the rename to HCraft
    if db is None:
        sys.exit("no HCraftDB (or VlaskyCommerceDB) in that file")
    return to_py(db)


def to_py(value):
    """lupa table -> dict/list (arrays become lists)."""
    if hasattr(value, "items") and callable(value.items):
        d = {k: to_py(v) for k, v in value.items()}
        if d and all(isinstance(k, int) for k in d) and sorted(d) == list(range(1, len(d) + 1)):
            return [d[i] for i in range(1, len(d) + 1)]
        return d
    return value


def lua_str(s):
    s = str(s).replace("\\", "\\\\").replace('"', '\\"').replace("\n", "\\n")
    return '"' + s + '"'


def lua_value(v, indent="  "):
    if isinstance(v, bool):
        return "true" if v else "false"
    if isinstance(v, (int, float)):
        return str(int(v)) if float(v).is_integer() else repr(v)
    if isinstance(v, str):
        return lua_str(v)
    if isinstance(v, list):
        return "{ " + ", ".join(lua_value(x, indent) for x in v) + " }"
    if isinstance(v, dict):
        parts = []
        for k in sorted(v, key=str):
            key = k if re.match(r"^[A-Za-z_][A-Za-z0-9_]*$", str(k)) else "[" + (lua_str(k) if isinstance(k, str) else str(k)) + "]"
            parts.append(f"{key} = {lua_value(v[k], indent)}")
        return "{ " + ", ".join(parts) + " }"
    if v is None:
        return "nil"
    raise TypeError(type(v))


def newest_vendor_scans(db):
    out = {}
    for side, profs in (db.get("vendors") or {}).items():
        for prof, rec in (profs or {}).items():
            if not isinstance(rec, dict) or not rec.get("items"):
                continue
            if prof not in out or (rec.get("t") or 0) > (out[prof].get("t") or 0):
                out[prof] = dict(rec, side=side)
    return out


def existing_block(path):
    """The tables the current generated block sets (ns.Data.*), or {}."""
    text = path.read_text(encoding="utf-8")
    if BEGIN not in text:
        return {}
    start = text.index(BEGIN)
    end = text.index(END, start)
    lua = lua51.LuaRuntime(unpack_returned_tuples=True, register_eval=False)
    run = lua.eval(
        "function(code) local env = { ns = { Data = {} } }; local fn, err = loadstring(code, 'block'); "
        "if not fn then error(err) end; setfenv(fn, env); fn(); return env.ns.Data end"
    )
    return to_py(run(text[start:end])) or {}


def replace_block(path, body):
    text = path.read_text(encoding="utf-8")
    block = f"{BEGIN}\n{body.rstrip()}\n{END}\n"
    if BEGIN in text:
        start = text.index(BEGIN)
        end = text.index(END, start) + len(END)
        if end < len(text) and text[end] == "\n":
            end += 1
        text = text[:start] + block + text[end:]
    else:
        text = text.rstrip("\n") + "\n\n" + block
    path.write_text(text, encoding="utf-8")


def render_recipes(scans, details, build, note):
    """The body of the generated block in Recipes.lua."""
    lines = [f"-- {note}. Don't edit by hand: re-run the script."]
    lines.append(f"ns.Data.RecipeBuild = {lua_str(build) if build else 'nil'}")
    lines.append("ns.Data.RecipeVendorScan = {")
    for prof in sorted(scans):
        rec = scans[prof]
        lines.append(f"  [{lua_str(prof)}] = {{ t = {int(rec.get('t') or 0)}, npc = {lua_str(rec.get('npc') or '?')}, side = {lua_str(rec.get('side') or '?')}, items = {{")
        for it in rec["items"]:
            keep = {k: it[k] for k in ("itemID", "fullName", "name", "cost", "rep", "skill", "spellID") if it.get(k) is not None}
            lines.append("    " + lua_value(keep) + ",")
        lines.append("  } },")
    lines.append("}")
    lines.append("ns.Data.RecipeDetails = {")
    for key in sorted(details):
        lines.append(f"  [{lua_str(key)}] = {lua_value(details[key])},")
    lines.append("}")
    return "\n".join(lines)


def main(argv=None):
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument("saved", help="path to SavedVariables/HCraft.lua")
    ap.add_argument("--dry-run", action="store_true", help="print what would be written")
    ap.add_argument("--data", help="the addon's Data folder (default: HCraft/Data in this repo)")
    ap.add_argument("--replace", action="store_true", help="don't keep what was built in before")
    args = ap.parse_args(argv)
    data_dir = pathlib.Path(args.data) if args.data else DATA
    db = load_saved(args.saved)
    old_recipes = {} if args.replace else existing_block(data_dir / "Recipes.lua")
    old_items = {} if args.replace else existing_block(data_dir / "Items.lua")

    scans = newest_vendor_scans(db)
    for prof, rec in (old_recipes.get("RecipeVendorScan") or {}).items():
        if isinstance(rec, dict) and rec.get("items") and (prof not in scans or (rec.get("t") or 0) > (scans[prof].get("t") or 0)):
            scans[prof] = rec
    details = dict(old_recipes.get("RecipeDetails") or {})
    for key, info in (db.get("recipeInfo") or {}).items():
        if isinstance(info, dict) and (info.get("reagents") or info.get("created")):
            # t: when it was read, so a reading from before a recipe change can be told apart
            keep = {k: info[k] for k in ("recipeID", "spellID", "created", "createdName", "count", "reagents", "src", "enchant", "t") if k in info}
            details[key] = keep
    build = old_recipes.get("RecipeBuild")
    scan_key = db.get("itemScan")
    if isinstance(scan_key, str) and ":" in scan_key:
        build = scan_key.split(":")[0]

    # every item ID the client confirmed by name: writs, what they ask for, crates and bundles,
    # recipe items, what they make, reagents. All of it is the addon's own domain.
    learned = {n: i for n, i in (db.get("items") or {}).items() if isinstance(n, str) and isinstance(i, int)}
    before = {n: i for n, i in (old_items.get("BakedItemIDs") or {}).items() if isinstance(i, int)}
    changed = sorted(n for n in learned if n in before and before[n] != learned[n])
    merged = dict(before)
    merged.update(learned)
    item_ids = {n: merged[n] for n in sorted(merged)}

    stamp = datetime.date.today().isoformat()
    recipes_body = render_recipes(scans, details, build,
                                  f"{stamp}: {sum(len(r['items']) for r in scans.values())} vendor items, {len(details)} recipe details"
                                  f"{', client build ' + build if build else ''}")

    item_lines = [f"-- {stamp}: {len(item_ids)} item IDs the client confirmed by name (vendor scans, AH, bags, item data). Don't edit by hand."]
    item_lines.append("ns.Data.BakedItemIDs = {")
    cur = ""
    for name, iid in item_ids.items():
        part = f"[{lua_str(name)}] = {iid}, "
        if len(cur) + len(part) > 100:
            item_lines.append("  " + cur.rstrip())
            cur = ""
        cur += part
    if cur:
        item_lines.append("  " + cur.rstrip())
    item_lines.append("}")
    items_body = "\n".join(item_lines)

    if args.dry_run:
        print(recipes_body[:3000])
        print(items_body[:1500])
    else:
        replace_block(data_dir / "Recipes.lua", recipes_body)
        replace_block(data_dir / "Items.lua", items_body)
    summary = ", ".join("%s %d" % (p, len(r["items"])) for p, r in sorted(scans.items()))
    print("vendor lists: " + (summary or "none"))
    new_ids = len([n for n in learned if n not in before])
    print(f"recipe details: {len(details)}; item IDs: {len(item_ids)} ({new_ids} new, {len(before)} built in before); client build: {build or '?'}")
    for n in changed:
        print(f"  changed: {n}: {before[n]} -> {learned[n]}")


if __name__ == "__main__":
    main()
