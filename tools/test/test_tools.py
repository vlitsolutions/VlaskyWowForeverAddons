#!/usr/bin/env python3
"""Offline tests for tools/bake_saved_data.py, tools/build_data.py and tools/package.py (no WoW, no network).

    python3 tools/test/test_tools.py
"""
import io
import json
import pathlib
import shutil
import sys
import tempfile
import unittest
import urllib.error
from contextlib import redirect_stdout

ROOT = pathlib.Path(__file__).resolve().parents[2]
sys.path.insert(0, str(ROOT / "tools"))

import bake_saved_data  # noqa: E402
import bake_wowhead_recipes  # noqa: E402
import build_data  # noqa: E402
import package  # noqa: E402
from lupa import lua51  # noqa: E402

SAVED = r'''
HCraftDB = {
  ["itemScan"] = "71139:2",
  ["vendors"] = {
    ["Alliance"] = {
      ["Alchemy"] = { ["t"] = 1795799885, ["npc"] = "Nina Surefire", ["items"] = {
        { ["itemID"] = 250381, ["fullName"] = "Recipe: Elixir of Lesser Spirit", ["name"] = "Elixir of Lesser Spirit", ["cost"] = 45, ["skill"] = 65, ["spellID"] = 4001 },
        { ["itemID"] = 271621, ["fullName"] = "Alchemy Certification", ["name"] = "Alchemy Certification", ["cost"] = 1000 },
      } },
    },
  },
  ["recipeInfo"] = {
    ["Alchemy:Elixir of Lesser Spirit"] = { ["created"] = 250380, ["createdName"] = "Elixir of Lesser Spirit", ["src"] = "tradeskill",
      ["reagents"] = { { ["id"] = 2447, ["name"] = "Peacebloom", ["n"] = 2 }, { ["id"] = 3371, ["name"] = "Leaded Vial", ["n"] = 1 } } },
    ["Alchemy:Nothing Yet"] = { ["src"] = "tooltip" },
  },
  ["items"] = { ["Recipe: Elixir of Lesser Spirit"] = 250381, ["Peacebloom"] = 2447, ["Waylaid Crate: Artisan Ingots"] = 248712, ["Random"] = 1 },
  ["log"] = { "a line with \"quotes\"" },
}
'''


def load_lua_data(data_dir):
    lua = lua51.LuaRuntime(unpack_returned_tuples=True, register_eval=False)
    ns = lua.table()
    ns.Data = lua.table()
    env = lua.eval("{ ipairs = ipairs, pairs = pairs, table = table, string = string, math = math, tostring = tostring, type = type }")
    run = lua.eval("function(code, ns, env) local fn = assert(loadstring(code)); setfenv(fn, env); return fn('HCraft', ns) end")
    for name in ("Factions.lua", "Items.lua", "Recipes.lua"):
        run((data_dir / name).read_text(encoding="utf-8"), ns, env)
    return ns.Data


class WowheadRecipeTests(unittest.TestCase):
    """tools/bake_wowhead_recipes.py: reagents read from Wowhead into the generated block."""

    def setUp(self):
        self.tmp = pathlib.Path(tempfile.mkdtemp())
        for name in ("Factions.lua", "Items.lua", "Recipes.lua"):
            shutil.copy(ROOT / "HCraft" / "Data" / name, self.tmp / name)
        old = bake_saved_data.existing_block(self.tmp / "Recipes.lua")["RecipeDetails"]
        self.key, self.info = next((k, v) for k, v in sorted(old.items()) if len(v["reagents"]) >= 2)
        self.same_key, self.same = next((k, v) for k, v in sorted(old.items()) if k != self.key)
        self.spell = int(self.info["spellID"])
        first = self.info["reagents"][0]
        self.pairs = [(int(first["id"]), int(first["n"]) + 1), (999001, 2)]
        same_pairs = [(int(r["id"]), int(r["n"])) for r in self.same["reagents"]]
        lines = [f"{self.spell}:" + ",".join(f"{i}*{n}" for i, n in self.pairs),
                 f"{int(self.same['spellID'])}:" + ",".join(f"{i}*{n}" for i, n in same_pairs),
                 "424242:1*1"]
        rows = self.pairs + same_pairs + [(1, 1)]
        head = f"RECIPES 3 ENTRIES {len(rows)} CHECK {sum(i * n for i, n in rows)}"
        self.file = self.tmp / "wowhead.txt"
        self.file.write_text("\n".join([head] + lines + ["NAMES 1", "999001|Test Reagent"]) + "\n", encoding="utf-8")

    def tearDown(self):
        shutil.rmtree(self.tmp)

    def run_tool(self, *extra):
        with redirect_stdout(io.StringIO()) as out:
            bake_wowhead_recipes.main([str(self.file), "--read", "2026-12-10", "--data", str(self.tmp), *extra])
        return out.getvalue()

    def test_updates_only_changed_recipes(self):
        out = self.run_tool()
        self.assertIn("1 recipes updated, 1 already the same, 1 unknown spells", out)
        new = bake_saved_data.existing_block(self.tmp / "Recipes.lua")["RecipeDetails"]
        info = new[self.key]
        self.assertEqual(info["src"], "wowhead")
        self.assertEqual(info["t"], 1796860800)  # 2026-12-10 00:00 UTC
        self.assertEqual([(r["id"], r["n"]) for r in info["reagents"]], self.pairs)
        self.assertEqual(info["reagents"][0]["name"], self.info["reagents"][0]["name"])
        self.assertEqual(info["reagents"][1]["name"], "Test Reagent")
        self.assertEqual(info["created"], self.info.get("created"))
        self.assertEqual(new[self.same_key], self.same)
        text = (self.tmp / "Recipes.lua").read_text(encoding="utf-8")
        self.assertIn("2026-12-10: 1 recipes' reagents from Wowhead. Don't edit by hand", text)
        self.assertEqual(text.count(bake_saved_data.BEGIN), 1)
        load_lua_data(self.tmp)  # still loads

    def test_dry_run_and_bad_file(self):
        before = (self.tmp / "Recipes.lua").read_text(encoding="utf-8")
        self.assertIn("(dry run)", self.run_tool("--dry-run"))
        self.assertEqual((self.tmp / "Recipes.lua").read_text(encoding="utf-8"), before)
        lines = self.file.read_text(encoding="utf-8").split("\n")
        lines[1] = lines[1].replace("*", "*1", 1)  # a copying mistake
        self.file.write_text("\n".join(lines), encoding="utf-8")
        with self.assertRaises(SystemExit):
            self.run_tool()


class BakeTests(unittest.TestCase):
    def setUp(self):
        self.tmp = pathlib.Path(tempfile.mkdtemp())
        for name in ("Factions.lua", "Items.lua", "Recipes.lua"):
            shutil.copy(ROOT / "HCraft" / "Data" / name, self.tmp / name)
        self.saved = self.tmp / "HCraft.lua"
        self.saved.write_text(SAVED, encoding="utf-8")

    def tearDown(self):
        shutil.rmtree(self.tmp)

    def bake(self):
        with redirect_stdout(io.StringIO()) as out:
            bake_saved_data.main([str(self.saved), "--data", str(self.tmp)])
        return out.getvalue()

    def test_bakes_vendor_lists_details_and_ids(self):
        out = self.bake()
        self.assertIn("Alchemy 2", out)
        data = load_lua_data(self.tmp)
        scan = data.RecipeVendorScan["Alchemy"]
        self.assertEqual(scan["npc"], "Nina Surefire")
        self.assertEqual(scan["items"][1]["itemID"], 250381)
        self.assertEqual(scan["items"][1]["spellID"], 4001)
        self.assertEqual(data.RecipeBuild, "71139")
        info = data.RecipeDetails["Alchemy:Elixir of Lesser Spirit"]
        self.assertEqual(info["created"], 250380)
        self.assertEqual(info["reagents"][1]["name"], "Peacebloom")
        self.assertIsNone(data.RecipeDetails["Alchemy:Nothing Yet"])  # nothing worth keeping
        self.assertEqual(data.BakedItemIDs["Recipe: Elixir of Lesser Spirit"], 250381)
        self.assertEqual(data.BakedItemIDs["Peacebloom"], 2447)  # a reagent
        self.assertEqual(data.BakedItemIDs["Waylaid Crate: Artisan Ingots"], 248712)
        self.assertEqual(data.BakedItemIDs["Random"], 1)  # the addon only learns names it tracks: all are kept
        self.assertIsNotNone(data.Recipes)  # the hand-written parts are still there

    def test_bakes_add_up(self):
        self.bake()
        other = SAVED.replace('["Random"] = 1', '["Random"] = 2, ["Linen Cloth"] = 2589').replace(
            '["Peacebloom"] = 2447, ', '')
        self.saved.write_text(other, encoding="utf-8")
        out = self.bake()
        data = load_lua_data(self.tmp)
        self.assertEqual(data.BakedItemIDs["Peacebloom"], 2447)  # kept from the first bake
        self.assertEqual(data.BakedItemIDs["Linen Cloth"], 2589)  # added by the second
        self.assertEqual(data.BakedItemIDs["Random"], 2)  # the newer saved file wins
        self.assertIn("changed: Random: 1 -> 2", out)
        with redirect_stdout(io.StringIO()):
            bake_saved_data.main([str(self.saved), "--data", str(self.tmp), "--replace"])
        data = load_lua_data(self.tmp)
        self.assertIsNone(data.BakedItemIDs["Peacebloom"])  # --replace starts over

    def test_reads_a_file_saved_before_the_rename(self):
        self.saved.write_text(SAVED.replace("HCraftDB = {", "VlaskyCommerceDB = {"), encoding="utf-8")
        out = self.bake()
        self.assertIn("Alchemy 2", out)
        self.assertEqual(load_lua_data(self.tmp).BakedItemIDs["Peacebloom"], 2447)

    def test_rerun_is_stable(self):
        self.bake()
        first = (self.tmp / "Recipes.lua").read_text() + (self.tmp / "Items.lua").read_text()
        self.bake()
        second = (self.tmp / "Recipes.lua").read_text() + (self.tmp / "Items.lua").read_text()
        self.assertEqual(first, second)
        self.assertEqual(second.count(bake_saved_data.BEGIN), 2)


class FakeResponse(io.BytesIO):
    def __enter__(self):
        return self

    def __exit__(self, *exc):
        return False


class FakeOpener:
    """Answers like the Game Data API: an item document per ID, name searches, 404 otherwise."""

    def __init__(self, items, searches):
        self.items, self.searches, self.urls = items, searches, []

    def __call__(self, req, timeout=None):
        url = req.full_url
        self.urls.append(url)
        if "oauth.battle.net" in url:
            return FakeResponse(json.dumps({"access_token": "t"}).encode())
        assert req.headers.get("Authorization") == "Bearer t"
        path = url.split(".com", 1)[1].split("?", 1)[0]
        if path.startswith("/data/wow/item/"):
            doc = self.items.get(int(path.rsplit("/", 1)[1]))
            if doc:
                return FakeResponse(json.dumps(doc).encode())
        if path == "/data/wow/search/item":
            name = urllib.parse.parse_qs(url.split("?", 1)[1]).get("name.en_US", [""])[0]
            results = [{"data": {"id": i, "name": {"en_US": name}}} for i in self.searches.get(name, [])]
            return FakeResponse(json.dumps({"results": results}).encode())
        raise urllib.error.HTTPError(url, 404, "Not Found", {}, None)


import urllib.parse  # noqa: E402


class BuildDataTests(unittest.TestCase):
    def setUp(self):
        self.tmp = pathlib.Path(tempfile.mkdtemp())
        for name in ("Factions.lua", "Items.lua", "Recipes.lua"):
            shutil.copy(ROOT / "HCraft" / "Data" / name, self.tmp / name)
        self.old_data, self.old_out = build_data.DATA, build_data.OUT
        build_data.DATA, build_data.OUT = self.tmp, self.tmp / "out"

    def tearDown(self):
        build_data.DATA, build_data.OUT = self.old_data, self.old_out
        shutil.rmtree(self.tmp)

    def api(self, items, searches):
        opener = FakeOpener(items, searches)
        api = build_data.Api("eu", opener=opener, min_interval=0)
        api.authorize("id", "secret")
        return api, opener

    def test_probe_finds_the_namespace_with_forever_items(self):
        api, opener = self.api({264040: {"id": 264040, "name": {"en_US": "Craftsman's Writ: Herbalist's Gloves"}}}, {})
        with redirect_stdout(io.StringIO()) as out:
            found = build_data.probe(api, "eu")
        self.assertTrue(found)  # every namespace answers in the fake, so all of them count
        self.assertIn("Forever's items are in", out.getvalue())

    def test_lookup_reads_recipes_and_writes_the_block(self):
        recipe = {
            "id": 250381, "name": {"en_US": "Recipe: Elixir of Lesser Spirit"},
            "preview_item": {"recipe": {
                "item": {"item": {"id": 250380}, "name": {"en_US": "Elixir of Lesser Spirit"}},
                "reagents": [{"reagent": {"id": 2447, "name": {"en_US": "Peacebloom"}}, "quantity": 2}],
            }},
        }
        boots = {"id": 253892, "name": {"en_US": "Pattern: Silky Boots"}, "preview_item": {}}
        api, opener = self.api({250381: recipe, 253892: boots}, {"Silky Boots": [253891]})
        scans, prefixes = build_data.load_addon_data()
        self.assertIn("Alchemy", scans)
        report = build_data.lookup(api, "static-eu", scans, prefixes)
        info = report["recipes"]["Alchemy:Elixir of Lesser Spirit"]
        self.assertEqual(info["created"], 250380)
        self.assertEqual(info["reagents"][0], {"id": 2447, "name": "Peacebloom", "n": 2})
        self.assertEqual(report["recipes"]["Tailoring:Silky Boots"]["created"], 253891)  # found by name search
        self.assertIn("Tailoring:Silky Gloves", report["missing"])
        self.assertFalse(any("Certification" in u for u in opener.urls))
        build_data.write_block(report)
        data = load_lua_data(self.tmp)
        self.assertEqual(data.ApiRecipeDetails["Alchemy:Elixir of Lesser Spirit"]["reagents"][1]["n"], 2)
        self.assertEqual(data.ApiItemCandidates["Silky Boots"], 253891)
        build_data.write_block(report)  # rewriting keeps one block
        self.assertEqual((self.tmp / "Recipes.lua").read_text().count(build_data.BEGIN), 1)

    def test_needs_credentials(self):
        with self.assertRaises(SystemExit):
            build_data.main(["--probe"])


class PackageTests(unittest.TestCase):
    def setUp(self):
        self.tmp = pathlib.Path(tempfile.mkdtemp())
        self.addon = self.tmp / "TestAddon"
        self.addon.mkdir()
        (self.addon / "Core.lua").write_text("local x = 1\n", encoding="utf-8")

    def tearDown(self):
        shutil.rmtree(self.tmp)

    def changelog(self, text):
        (self.addon / "CHANGELOG.md").write_text(text, encoding="utf-8")

    def problems(self, version="1.2.0"):
        return [p for p in package.check(self.addon, ["Core.lua"], version) if "CHANGELOG" in p]

    def test_needs_an_entry_for_the_toc_version(self):
        self.assertIn("missing", self.problems()[0])
        self.changelog("# Changelog\n\nNo entries yet.\n")
        self.assertIn("no '## <version> - <date>' entry", self.problems()[0])
        self.changelog("# Changelog\n\n## 1.1.0 - 2026-01-01\n- old\n")
        self.assertIn("newest entry is 1.1.0, but the .toc says 1.2.0", self.problems()[0])
        self.changelog("# Changelog\n\n## 1.2.0 - 2026-02-01\n\n## 1.1.0 - 2026-01-01\n- old\n")
        self.assertIn("entry for 1.2.0 is empty", self.problems()[0])
        self.changelog("# Changelog\n\n## [1.2.0] - 2026-02-01\n### Added\n- new\n\n## 1.1.0 - 2026-01-01\n- old\n")
        self.assertEqual(self.problems(), [])
        self.assertEqual(package.changelog_entry(self.addon), ("1.2.0", "### Added\n- new"))
        self.assertEqual(package.check(self.addon, ["Core.lua"]), [])  # no version given: not checked

    def test_the_addon_changelog_starts_with_the_toc_version(self):
        meta, _ = package.toc_info(ROOT / "HCraft" / "HCraft.toc")
        version, body = package.changelog_entry(ROOT / "HCraft")
        self.assertEqual(version, meta["Version"], "add an entry for the new version at the top of HCraft/CHANGELOG.md")
        self.assertTrue(body)
        with redirect_stdout(io.StringIO()) as out:
            package.main(["--changelog"])
        self.assertEqual(out.getvalue().strip(), body)


if __name__ == "__main__":
    unittest.main(verbosity=1)
