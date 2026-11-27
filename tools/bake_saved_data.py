#!/usr/bin/env python3
"""Build in-game scans into VlaskyCommerce's data, so nobody else has to make them.

    python3 tools/bake_saved_data.py "<WoW>/_forever_/WTF/Account/<account>/SavedVariables/VlaskyCommerce.lua"

Run it once per WoW patch, after one character has:
  - opened each profession's recipe vendor at the supply camp (the recipe lists, costs, gates
    and item IDs),
  - let the addon read the recipes (it does that by itself after login, or open the vendors /
    the profession windows) for what each recipe makes and its reagents,
  - typed /vcomm save (WoW writes saved data only on reload or logout).

It reads VlaskyCommerceDB (sandboxed: the file is evaluated with no functions available) and
rewrites the generated blocks between the BEGIN/END GENERATED markers in
  VlaskyCommerce/Data/Recipes.lua - RecipeVendorScan, RecipeDetails, RecipeBuild
  VlaskyCommerce/Data/Items.lua   - BakedItemIDs (recipe items, what they make, reagents, crates)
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
DATA = ROOT / "VlaskyCommerce" / "Data"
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
    db = env["VlaskyCommerceDB"]
    if db is None:
        sys.exit("no VlaskyCommerceDB in that file")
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


def main(argv=None):
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument("saved", help="path to SavedVariables/VlaskyCommerce.lua")
    ap.add_argument("--dry-run", action="store_true", help="print what would be written")
    ap.add_argument("--data", help="the addon's Data folder (default: VlaskyCommerce/Data in this repo)")
    args = ap.parse_args(argv)
    data_dir = pathlib.Path(args.data) if args.data else DATA
    db = load_saved(args.saved)

    scans = newest_vendor_scans(db)
    details = {}
    for key, info in (db.get("recipeInfo") or {}).items():
        if isinstance(info, dict) and (info.get("reagents") or info.get("created")):
            keep = {k: info[k] for k in ("recipeID", "spellID", "created", "createdName", "count", "reagents", "src", "enchant") if k in info}
            details[key] = keep
    build = None
    scan_key = db.get("itemScan")
    if isinstance(scan_key, str) and ":" in scan_key:
        build = scan_key.split(":")[0]

    # item IDs worth shipping: recipe items, what they make, their reagents, crates
    learned = db.get("items") or {}
    wanted = set()
    for prof, rec in scans.items():
        for it in rec["items"]:
            if it.get("fullName"):
                wanted.add(it["fullName"])
    for info in details.values():
        if info.get("createdName"):
            wanted.add(info["createdName"])
        for r in info.get("reagents") or []:
            if r.get("name"):
                wanted.add(r["name"])
    for name in learned:
        if name.startswith(("Waylaid Crate: ", "Sealed Waylaid Crate: ")):
            wanted.add(name)
    item_ids = {n: learned[n] for n in sorted(wanted) if isinstance(learned.get(n), int)}

    stamp = datetime.date.today().isoformat()
    lines = [f"-- {stamp}: {sum(len(r['items']) for r in scans.values())} vendor items, {len(details)} recipe details"
             f"{', client build ' + build if build else ''}. Don't edit by hand: re-run the script."]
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
    recipes_body = "\n".join(lines)

    item_lines = [f"-- {stamp}: item IDs the client confirmed by name (vendor scans, AH, bags). Don't edit by hand."]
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
    print(f"recipe details: {len(details)}; item IDs: {len(item_ids)}; client build: {build or '?'}")


if __name__ == "__main__":
    main()
