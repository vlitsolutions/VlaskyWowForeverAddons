# Vlasky WoW: Forever Addons

Quality-of-life addons for **World of Warcraft: Forever** by vlitsolutions.

Forever runs on the modern (Midnight, 12.x) client, so these addons use the Mainline API, the Lua 5.1 sandbox and TOC Interface **16001**.

| Addon | What it does |
|---|---|
| [VlaskyCommerce](VlaskyCommerce/README.md) | Azeroth Commerce Authority / Durotar Supply and Logistics: Craftsman's Writs, Waylaid Crates, Merchant's Favor recipes, AH costs and reputation per gold |

## Install

Copy an addon folder (for example `VlaskyCommerce`) into:

```
World of Warcraft\_forever_\Interface\AddOns\
```

so that the path is `AddOns\VlaskyCommerce\VlaskyCommerce.toc`. Only the addon folders go there, not `tools/`.

For development, link the folder instead of copying it (cmd, no admin needed):

```
mklink /J "D:\Games\World of Warcraft\_forever_\Interface\AddOns\VlaskyCommerce" "<repo>\VlaskyCommerce"
```

## Tests

The addon code runs outside the game in real Lua 5.1 (through `lupa`), against a small mock of the WoW API:

```
pip install lupa
python3 tools/test/run_tests.py       # scenario tests: Alliance and Horde, with and without Blizzard templates
python3 tools/test/globals_check.py   # every global read or written, taken from Lua 5.1 bytecode
```

**`run_tests.py`** loads the files in `.toc` order, like the client does. It covers:
- data counts, filters and grouping;
- bag scanning and crate states;
- turn-in, reputation and coin-pouch learning;
- price ladders;
- the AH full scan and targeted searches, including timeouts and retries;
- vendor scans;
- a smoke test of every window tab, the AH tabs and the minimap tooltip.

It fails on any global the addon leaks.

**`globals_check.py`** reports any global that isn't on its known-API list, including in code paths the scenario tests never reach.

The mock lays frames out lazily, the way the client does: a frame sized only by its anchors reads 0 wide until the next frame, when `OnSizeChanged` fires. It checks behaviour, not every widget call signature, so in-game testing is still needed after big UI changes.

## Reading an addon's log

The addons keep a log in their saved data, which WoW writes on `/reload`, logout or exit:

```
python3 tools/read_log.py "<WoW>/_forever_/WTF/Account/<account>/SavedVariables/VlaskyCommerce.lua"           # latest session
python3 tools/read_log.py ... --errors   # only errors and warnings
python3 tools/read_log.py ... --last 300
```

## Layout

```
VlaskyCommerce/
  VlaskyCommerce.toc
  Core/      namespace, events, saved variables, helpers
  Data/      seed data: factions, items, writs, crates, recipes
  Modules/   inventory, reputation, writs, crates, vendor scan, pricing, AH scanner
  UI/        widgets, main window and tabs, minimap button, AH tabs
tools/read_log.py   print an addon's log from its SavedVariables file
tools/test/         WoW API mock and test runners
```
