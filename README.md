# Vlasky WoW: Forever Addons

Quality-of-life addons for **World of Warcraft: Forever** by vlitsolutions.

Forever runs on the modern (Midnight, 12.x) client, so these addons use the Mainline API, the Lua 5.1 sandbox and TOC Interface **16001**.

| Addon | What it does |
|---|---|
| [HCraft](HCraft/README.md) - Writs, Waylaid & Commerce Authority Broker (formerly VlaskyCommerce). [Changelog](HCraft/CHANGELOG.md) | Azeroth Commerce Authority / Durotar Supply and Logistics: Craftsman's Writs, Waylaid Crates, Merchant's Favor recipes, AH costs and reputation per gold |

The code and data are protected (© 2026 vlitsolutions, all rights reserved). [`AGENTS.md`](AGENTS.md) tells AI agents and other tools not to copy the code or read the data; a copy ships inside the addon. The page kit for CurseForge and Wago (name, summary, description, logo, screenshots) is in [`public/`](public/README.md).

## Install

Copy an addon folder (for example `HCraft`) into:

```
World of Warcraft\_forever_\Interface\AddOns\
```

so that the path is `AddOns\HCraft\HCraft.toc`. Only the addon folders go there, not `tools/`.

For development, link the folder instead of copying it (cmd, no admin needed):

```
mklink /J "D:\Games\World of Warcraft\_forever_\Interface\AddOns\HCraft" "<repo>\HCraft"
```

## Tests

The addon code runs outside the game in real Lua 5.1 (through `lupa`), against a small mock of the WoW API:

```
pip install lupa
python3 tools/test/run_tests.py       # scenario tests: Alliance and Horde, with and without Blizzard templates
python3 tools/test/globals_check.py   # every global read or written, taken from Lua 5.1 bytecode
python3 tools/test/test_tools.py      # the data build scripts below and the packager, on fixtures (no WoW, no network)
python3 tools/test/test_locales.py    # every translation key is used, translated and keeps its format specifiers
```

**`run_tests.py`** loads the files in `.toc` order, like the client does. It covers:
- data counts, filters and grouping;
- bag scanning and crate states;
- turn-in, reputation and coin-pouch learning, one-time writs (done, spare copies, level limits) and the move to the December 8, 2026 writ rules;
- the one-time supply quests: recognised by their rewards in the quest window and the quest log, or by name among completed quests, with their progress;
- price ladders and whole-listing costs, and item search rows read the way Forever sends them (a row of "x7" is seven one-item auctions at that price);
- buying: one click per purchase, with WoW's purchase call made first in the click (the mock blocks it otherwise, as WoW does), commodity prices confirmed only if they aren't above the button's price;
- the AH full scan and targeted searches, including Blizzard's one full scan per 15 minutes per account (another addon's scan read, no answer, a late, empty or unread list), timeouts, retries and random-suffix gear (name searches);
- vendor scans, recipe tooltips, recipe schematics and the profession window, and fresh readings replacing data from before a recipe change;
- finding what recipes make: the ID step of known pairs, then the IDs around each recipe;
- money columns (every unit in its own slot, zeros shown), greyed-out rows and expandable recipe rows;
- a smoke test of every window tab, the AH tabs (including shift-click search) and the minimap tooltip.

It fails on any global the addon leaks.

**`globals_check.py`** reports any global that isn't on its known-API list, including in code paths the scenario tests never reach.

The mock lays frames out lazily, the way the client does: a frame sized only by its anchors reads 0 wide until the next frame, when `OnSizeChanged` fires. It checks behaviour, not every widget call signature, so in-game testing is still needed after big UI changes.

## Packaging for CurseForge / Wago

```
python3 tools/package.py        # dist/HCraft-<version>.zip
```

The zip holds the `HCraft` folder itself, as WoW and the CurseForge app expect. It's only written if every file the .toc lists exists and compiles, no Lua file sits outside the list, and `HCraft/CHANGELOG.md` starts with an entry for the .toc's version. Upload it on the project's Files page and pick the WoW: Forever game version.

**Changelog:** every version gets an entry at the top of [`HCraft/CHANGELOG.md`](HCraft/CHANGELOG.md), headed `## <version> - <date>`, written for players (what's new, changed or fixed, not how). The file ships in the zip. When uploading, paste the entry into the file's **Changelog** box (switch it to Markdown):

```
python3 tools/package.py --changelog   # prints the newest entry
```

## Page screenshots

`tools/screens/make_screens.py` renders the feature images in `public/screenshots/` from the addon's own UI: it runs the addon in the mock with a made-up play session (`scene.lua`), collects every visible frame, texture and text (`collect.lua`, with `pre.lua` recording what the test mock doesn't keep), draws them in a WoW-like style (`render.py`) and adds the captions and callouts (`compose.py`). Fonts and icons are free stand-ins; no game art is used.

```
pip install lupa pillow
python3 tools/screens/make_screens.py          # public/screenshots/*.png
python3 tools/screens/make_screens.py --raw    # also the bare UI renders, in tools/out/screens/
```

## Reading an addon's log

The addons keep a log in their saved data, which WoW writes on `/reload`, logout or exit:

```
python3 tools/read_log.py "<WoW>/_forever_/WTF/Account/<account>/SavedVariables/HCraft.lua"           # latest session
python3 tools/read_log.py ... --errors   # only errors and warnings
python3 tools/read_log.py ... --last 300
```

## Building data in, once per WoW patch

Some data is the same for every player and only changes with a patch: the recipe vendors' lists, what each recipe makes and its reagents, the item IDs of Forever's new items. Instead of every player gathering it in game, one character gathers it once and it's built into the addon:

1. In game, with the addon installed: open each profession's recipe vendor at the supply camp, log in once more (the addon reads every recipe's tooltip after login), open your profession windows if you have them, press **Find made items** on the Recipes tab (or `/hcraft identify`) and wait about a minute, then `/hcraft save`.
2. Build it in:

   ```
   python3 tools/bake_saved_data.py "<WoW>/_forever_/WTF/Account/<account>/SavedVariables/HCraft.lua"
   ```

   It rewrites only the generated blocks (between `BEGIN GENERATED` / `END GENERATED`) in `HCraft/Data/Recipes.lua` and `Data/Items.lua`. Every item ID the character learned goes in (the addon only learns the names it tracks), merged with what was built in before, so bakes from several characters add up; the saved file wins where they differ and the script lists those. `--replace` starts from nothing.
3. Check it: `python3 tools/test/run_tests.py`, then package (below).

**Blizzard's Game Data API** (`tools/build_data.py`) is the other way to build data, if WoW: Forever's items are in it. It needs your own free API client (develop.battle.net) in `BLIZZARD_CLIENT_ID` / `BLIZZARD_CLIENT_SECRET`:

```
python3 tools/build_data.py --probe                       # which namespace, if any, has Forever's items
python3 tools/build_data.py --namespace <ns> --write      # recipes, what they make, reagents -> Data/Recipes.lua
```

**When a hotfix changes recipes and nobody can read them in game**, `tools/bake_wowhead_recipes.py` builds in Wowhead's current reagents. Wowhead refuses plain downloads, so they're read in a browser from its spell tooltips (`nether.wowhead.com/forever/tooltip/spell/<spellID>`) and compared there with the built-in data (the repository is public, so the page can fetch `Data/Recipes.lua` from GitHub). Only the recipes that differ are written down, in the format the script's help describes, with a checksum:

```
python3 tools/bake_wowhead_recipes.py tools/out/wowhead_recipes_<date>.txt --read <date>
```

Those recipes get Wowhead's reagents, marked as read that day, so they beat readings from before the change; a recipe read again in game still replaces them. The December 8, 2026 hotfixes were done this way on December 10 (128 recipes).

It sends one request per recipe and one name search per made item, at most 10 a second. It never crawls ID ranges: the item search stops at 1,000 results, and the forum workaround for that isn't something Blizzard has said is fine. In game, item IDs from either script are still checked against the client's item names.

## Translations

`HCraft/Locales/<locale>.lua` holds HCraft's own words in German, French, Spanish (also used by Latin American clients) and Russian. The code writes `L["English text"]`, and anything not translated falls back to the English text. Names from the game (items, recipes, the faction, standings) aren't in these files: the client supplies them in its own language, and game data is matched by item, spell and faction ID.

To add or change a string, wrap it in `L["..."]`, add it to every locale file, then check:

```
python3 tools/l10n/keys.py --check            # keys the code no longer uses
python3 tools/test/test_locales.py            # every key translated, format specifiers kept in order
python3 tools/test/run_tests.py               # also runs each language through every window (tests_locale.lua)
python3 tools/screens/locale_review.py deDE   # renders the UI in that language, to check that labels fit
```

## Layout

```
HCraft/
  HCraft.toc
  CHANGELOG.md  what changed in each version (ships in the zip)
  Core/      namespace, events, saved variables, helpers
  Locales/   translations (deDE, frFR, esES for esES and esMX, ruRU)
  Data/      seed data: factions, items, writs, crates, recipes
  Modules/   inventory, reputation, writs, crates, vendor scan, pricing, AH scanner
  UI/        widgets, main window and tabs, minimap button, AH tabs
tools/read_log.py         print an addon's log from its SavedVariables file
tools/bake_saved_data.py  build an in-game scan into the addon's data
tools/build_data.py       look items up in Blizzard's Game Data API (needs your own API client)
tools/test/               WoW API mock and test runners
tools/l10n/keys.py        lists every translation key the code uses
tools/screens/            page screenshots rendered from the addon's UI
tools/package.py          builds the uploadable zip (dist/)
public/                   CurseForge / Wago page kit: name, summary, description, logo, screenshots
AGENTS.md                 rules for AI agents (a copy ships in HCraft/)
```
