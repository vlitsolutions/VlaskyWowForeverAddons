#!/usr/bin/env python3
"""Look up the items VlaskyCommerce needs in Blizzard's Game Data API, once per WoW patch.

You need a (free) API client from https://develop.battle.net/access/clients. Keep its
credentials out of the repo and out of chats: set them in your shell for the run.

    export BLIZZARD_CLIENT_ID=...  BLIZZARD_CLIENT_SECRET=...
    (PowerShell: $env:BLIZZARD_CLIENT_ID="..."; $env:BLIZZARD_CLIENT_SECRET="...")

    python3 tools/build_data.py --probe              # which namespace, if any, has WoW: Forever's items
    python3 tools/build_data.py --namespace NS       # look the recipes up, write tools/out/api_data.json
    python3 tools/build_data.py --namespace NS --write   # ... and the generated block in Data/Recipes.lua

What it asks for: one request per Merchant's Favor recipe item (their IDs come from the built-in
vendor lists, Data/Recipes.lua) and one name search per item a recipe makes. That's a few hundred
requests, sent at most 10 a second (Blizzard allows 100 a second and 36,000 an hour). It never
crawls ID ranges: the item search stops at 1,000 results, and the forum workaround for that isn't
something Blizzard has said is fine.

The block it writes (ns.Data.ApiRecipeDetails, ns.Data.ApiItemCandidates) is used only where the
game itself hasn't told the addon anything, and item IDs are still checked against the client's
item names in game.
"""
import argparse
import base64
import json
import os
import pathlib
import sys
import time
import urllib.error
import urllib.parse
import urllib.request

ROOT = pathlib.Path(__file__).resolve().parents[1]
DATA = ROOT / "VlaskyCommerce" / "Data"
OUT = ROOT / "tools" / "out"
BEGIN = "-- BEGIN GENERATED (tools/build_data.py)"
END = "-- END GENERATED (tools/build_data.py)"

# items that exist only in WoW: Forever, to tell whether a namespace has its data
PROBE_ITEMS = {
    264040: "Craftsman's Writ: Herbalist's Gloves",
    250381: "Recipe: Elixir of Lesser Spirit",
    248712: "Waylaid Crate: Artisan Ingots",
}


class Api:
    """Blizzard Game Data API with a client-credentials token, a rate limit and retries."""

    def __init__(self, region, locale="en_US", opener=None, min_interval=0.1):
        self.region = region
        self.locale = locale
        self.opener = opener or urllib.request.urlopen
        self.min_interval = min_interval
        self.last = 0.0
        self.token = None
        self.requests = 0

    def authorize(self, client_id, client_secret):
        basic = base64.b64encode(f"{client_id}:{client_secret}".encode()).decode()
        req = urllib.request.Request(
            "https://oauth.battle.net/token",
            data=b"grant_type=client_credentials",
            headers={"Authorization": "Basic " + basic, "Content-Type": "application/x-www-form-urlencoded"},
            method="POST",
        )
        with self.opener(req, timeout=30) as resp:
            self.token = json.loads(resp.read().decode())["access_token"]

    def get(self, path, namespace, **params):
        """JSON for a path, or None on 404. Retries 429 / 5xx a few times."""
        params = {"namespace": namespace, "locale": self.locale, **params}
        url = f"https://{self.region}.api.blizzard.com{path}?{urllib.parse.urlencode(params)}"
        for attempt in range(4):
            wait = self.min_interval - (time.monotonic() - self.last)
            if wait > 0:
                time.sleep(wait)
            self.last = time.monotonic()
            self.requests += 1
            req = urllib.request.Request(url, headers={"Authorization": "Bearer " + (self.token or "")})
            try:
                with self.opener(req, timeout=30) as resp:
                    return json.loads(resp.read().decode())
            except urllib.error.HTTPError as err:
                if err.code == 404:
                    return None
                if err.code in (429, 500, 502, 503, 504) and attempt < 3:
                    time.sleep(1.5 * (attempt + 1))
                    continue
                raise
        return None


def load_addon_data():
    """The built-in vendor lists and the guide's recipe list, read from the addon's data files."""
    from lupa import lua51

    lua = lua51.LuaRuntime(unpack_returned_tuples=True, register_eval=False)
    ns = lua.table()
    ns.Data = lua.table()
    env = lua.eval("{ ipairs = ipairs, pairs = pairs, table = table, string = string, math = math, tostring = tostring, type = type }")
    run = lua.eval("function(code, ns, env) local fn = assert(loadstring(code)); setfenv(fn, env); return fn('VlaskyCommerce', ns) end")
    for name in ("Factions.lua", "Items.lua", "Recipes.lua"):
        run((DATA / name).read_text(encoding="utf-8"), ns, env)
    scans = {}
    for prof, scan in (ns.Data.RecipeVendorScan or {}).items():
        items = []
        for it in scan["items"].values():
            items.append({k: it[k] for k in ("itemID", "fullName", "name", "cost") if it[k] is not None})
        scans[prof] = items
    prefixes = dict(ns.Data.RECIPE_PREFIX.items())
    return scans, prefixes


def probe(api, region):
    found = []
    for ns_name in (f"static-{region}", f"static-classic-{region}", f"static-classic1x-{region}", f"static-classicann-{region}"):
        hits = []
        for item_id, expected in PROBE_ITEMS.items():
            try:
                data = api.get(f"/data/wow/item/{item_id}", ns_name)
            except urllib.error.HTTPError as err:
                hits.append(f"{item_id}: HTTP {err.code}")
                continue
            name = data and data.get("name")
            if isinstance(name, dict):
                name = name.get(api.locale)
            hits.append(f"{item_id}: {name!r}" if data else f"{item_id}: not there")
            if name == expected:
                found.append(ns_name)
        print(f"{ns_name:28} " + "; ".join(hits))
    found = sorted(set(found))
    if found:
        print("Forever's items are in: " + ", ".join(found))
    else:
        print("No namespace has WoW: Forever's items (yet). The in-game scan is the way: tools/bake_saved_data.py.")
    return found


def text(value, locale):
    if isinstance(value, dict):
        return value.get(locale) or next(iter(value.values()), None)
    return value


def recipe_details(item, locale):
    """Made item and reagents from an item document, in the retail shape when it has one:
    preview_item.recipe = { item: {...}, reagents: [ { reagent: { id, name }, quantity } ] }."""
    preview = item.get("preview_item") or {}
    recipe = preview.get("recipe") or {}
    out = {}
    made = recipe.get("item") or {}
    made_item = made.get("item") if isinstance(made.get("item"), dict) else made
    if made_item.get("id"):
        out["created"] = made_item["id"]
    if made.get("name") or made_item.get("name"):
        out["createdName"] = text(made.get("name") or made_item.get("name"), locale)
    reagents = []
    for r in recipe.get("reagents") or []:
        reagent = r.get("reagent") or {}
        if reagent.get("id"):
            reagents.append({"id": reagent["id"], "name": text(reagent.get("name"), locale), "n": r.get("quantity") or 1})
    if reagents:
        out["reagents"] = reagents
    return out


def search_exact(api, namespace, name):
    """Item IDs whose name is exactly `name` (one search, first page)."""
    data = api.get("/data/wow/search/item", namespace, **{f"name.{api.locale}": name, "orderby": "id", "_page": 1})
    ids = []
    for result in (data or {}).get("results") or []:
        doc = result.get("data") or {}
        if text(doc.get("name"), api.locale) == name and doc.get("id"):
            ids.append(doc["id"])
    return ids


def lookup(api, namespace, scans, prefixes):
    report = {"namespace": namespace, "recipes": {}, "created": {}, "missing": []}
    for prof, items in sorted(scans.items()):
        prefix = prefixes.get(prof, "")
        for it in items:
            if not it.get("fullName", "").startswith(prefix) or not it.get("cost"):
                continue  # certifications, hammers, cooking supplies
            doc = api.get(f"/data/wow/item/{it['itemID']}", namespace)
            key = f"{prof}:{it['name']}"
            if not doc:
                report["missing"].append(key)
                continue
            info = recipe_details(doc, api.locale)
            info["recipeID"] = it["itemID"]
            made_name = info.get("createdName") or (None if (prof == "Enchanting" and it["name"].startswith("Enchant ")) else it["name"])
            if made_name and not info.get("created"):
                ids = search_exact(api, namespace, made_name)
                if len(ids) == 1:
                    info["created"], info["createdName"] = ids[0], made_name
            if info.get("created") and info.get("createdName"):
                report["created"][info["createdName"]] = info["created"]
            report["recipes"][key] = info
    return report


def lua_str(s):
    return '"' + str(s).replace("\\", "\\\\").replace('"', '\\"') + '"'


def write_block(report):
    lines = [f"-- {time.strftime('%Y-%m-%d')}: Blizzard Game Data API, namespace {report['namespace']}. Don't edit by hand."]
    lines.append("ns.Data.ApiRecipeDetails = {")
    for key in sorted(report["recipes"]):
        info = report["recipes"][key]
        if not info.get("reagents") and not info.get("created"):
            continue
        parts = [f"recipeID = {info['recipeID']}"]
        if info.get("created"):
            parts.append(f"created = {info['created']}")
        if info.get("createdName"):
            parts.append(f"createdName = {lua_str(info['createdName'])}")
        if info.get("reagents"):
            rs = ", ".join("{ id = %d, name = %s, n = %d }" % (r["id"], lua_str(r.get("name") or ""), r["n"]) for r in info["reagents"])
            parts.append("reagents = { " + rs + " }")
        parts.append('src = "api"')
        lines.append(f"  [{lua_str(key)}] = {{ {', '.join(parts)} }},")
    lines.append("}")
    lines.append("ns.Data.ApiItemCandidates = {")
    for name in sorted(report["created"]):
        lines.append(f"  [{lua_str(name)}] = {report['created'][name]},")
    lines.append("}")
    path = DATA / "Recipes.lua"
    body = "\n".join(lines)
    current = path.read_text(encoding="utf-8")
    block = f"{BEGIN}\n{body}\n{END}\n"
    if BEGIN in current:
        start = current.index(BEGIN)
        end = current.index(END, start) + len(END)
        if end < len(current) and current[end] == "\n":
            end += 1
        current = current[:start] + block + current[end:]
    else:
        current = current.rstrip("\n") + "\n\n" + block
    path.write_text(current, encoding="utf-8")


def main(argv=None, api=None):
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument("--region", default="eu", choices=("eu", "us", "kr", "tw"))
    ap.add_argument("--probe", action="store_true", help="only find out which namespace has Forever's items")
    ap.add_argument("--namespace", help="namespace to read (see --probe)")
    ap.add_argument("--write", action="store_true", help="also write the generated block in Data/Recipes.lua")
    args = ap.parse_args(argv)
    if api is None:
        cid, secret = os.environ.get("BLIZZARD_CLIENT_ID"), os.environ.get("BLIZZARD_CLIENT_SECRET")
        if not cid or not secret:
            sys.exit("Set BLIZZARD_CLIENT_ID and BLIZZARD_CLIENT_SECRET first (see --help).")
        api = Api(args.region)
        api.authorize(cid, secret)
    if args.probe or not args.namespace:
        probe(api, args.region)
        return 0
    scans, prefixes = load_addon_data()
    if not scans:
        sys.exit("No built-in vendor lists in Data/Recipes.lua: run tools/bake_saved_data.py first.")
    report = lookup(api, args.namespace, scans, prefixes)
    OUT.mkdir(parents=True, exist_ok=True)
    (OUT / "api_data.json").write_text(json.dumps(report, indent=1, ensure_ascii=False), encoding="utf-8")
    with_reagents = sum(1 for r in report["recipes"].values() if r.get("reagents"))
    print(f"{len(report['recipes'])} recipes found ({with_reagents} with reagents), {len(report['created'])} made items, "
          f"{len(report['missing'])} not in this namespace; {api.requests} requests. Report: tools/out/api_data.json")
    if args.write:
        write_block(report)
        print("Data/Recipes.lua updated.")
    return 0


if __name__ == "__main__":
    sys.exit(main())
