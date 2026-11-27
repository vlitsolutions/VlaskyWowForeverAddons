# Vlasky Commerce

A helper for the WoW: Forever supply factions, **Azeroth Commerce Authority** (Alliance) and **Durotar Supply and Logistics** (Horde). It tracks Craftsman's Writs, Waylaid Supply Crates and Merchant's Favor recipes, and prices them on the Auction House.

The addon picks the right faction from your character. Alliance characters see Three Corners (Redridge) and its vendors; Horde characters see the Crossroads (Barrens).

## Install

Copy the `VlaskyCommerce` folder to:

```
World of Warcraft\_forever_\Interface\AddOns\VlaskyCommerce\VlaskyCommerce.toc
```

The `.toc` must sit directly inside `AddOns\VlaskyCommerce\`. The addon targets Interface **16001** (Forever 1.60.1). After a Forever patch the number may change. Until the addon is updated, tick "Load out of date AddOns".

## Opening it

- **Minimap button:**
  - Left-click opens the window.
  - Right-click opens it on the Waylaid Crates tab.
  - Drag to move the button around the minimap.
  - Hovering shows a summary: standing, Favor, reputation gained today, writs delivered and waiting, writs ready in your bags (with the rep each gives and the turn-in zone), sealed crates and the reset timer.
- **Addon compartment:** the same entry is in the minimap's addon menu.
- **Slash command:** `/vcomm` (or `/vlaskycommerce`).

The window header shows your standing and progress, Merchant's Favor, reputation gained today and the time until the daily reset. It also has a **Waypoint to camp** button.

## Window tabs

### Craftsman's Writs

All 150 writs: 45 Journeyman (75 rep), 60 Expert (125 rep) and 45 Artisan (200 rep).

**Grouping and filters:**
- **Group** by zone (Kalimdor first, then the Eastern Kingdoms), reputation tier, profession, or none. Each group header shows the rep, how many writs you delivered today and how many are ready.
- **Filters:**
  - rep (75 / 125 / 200);
  - zone or a whole continent;
  - profession;
  - search (order, customer or zone);
  - "Hide delivered today";
  - "Only writs in my bags".
  - Example: "Zone: Stranglethorn Vale" lists the 5 orders turned in there.

**Columns:**
- status;
- order;
- profession;
- customer and zone;
- rep;
- average coin;
- crafted item have / need;
- writs in bags;
- what's left to buy on the AH.

Status icons: ✓ means delivered today, `!` means ready in your bags, and the hourglass means it's in your bags but already delivered today, so it waits for the reset.

Shift-click a row to link the writ in chat; Ctrl-click links the crafted item.

### Waylaid Crates

All 30 crate types, grouped by tier, with filters for tier, goods, "Only crates I carry" and "Only bundles I can fill".

**Columns:**
- Favor and coin per crate;
- unfilled crates in your bags;
- each bundle option, colored by what you own;
- the cheapest way to finish a bundle on the AH.

**Colors:**
- **yellow**: you have part of the bundle;
- **green**: you have all of it;
- **blue ✓ + count**: sealed crates in your bags, ready for Marcy Baker or Dokimi.

Partly filled crates count the progress already inside them.

### Recipes

Every Merchant's Favor recipe by profession, grouped by the reputation it needs.

- Columns: skill, the crafted item's required level, Favor cost, required standing.
- Status: known, buyable now, or locked.
- Filters: "Only what I can buy now" and "Hide known".

The list starts from guide data. When you open a profession vendor at the camp, its real list (costs, gates, already-known recipes) replaces the guide data for that profession.

## Auction House tabs

When the AH opens, two tabs appear after Blizzard's tabs: **Craftsman** and **Waylaid**.

**Buttons:**
- **Full scan**: one snapshot of the whole AH, about 15 minutes apart (a Blizzard limit). This is the cheapest way to price everything at once. Item names seen in the scan also teach the addon item IDs (writs, recipes, crates).
- **Refresh shown**: re-searches only the rows on screen, to get current prices before you buy.
- **Stop**: clears the search queue.

**Craftsman** (same filters and grouping as the writs tab), per order:
- the writ (if you don't carry one);
- the missing crafted items;
- the recipe (if you don't know it);
- the total you'd pay;
- **reputation per gold**, sorted best first;
- the price age.

**Waylaid**, per crate:
- Favor and coin;
- the crate (if you don't carry one);
- the cheapest bundle to finish, and its cost;
- the total, and cost per Favor.

**How prices are handled:**
- **Prices are snapshots.** Every price shows its age. Prices older than 2 hours are marked stale and older than 24 hours old. Listings can sell before you get to them, so check before buying.
- **Costs are listing ladders, not just the lowest price.** Buying 20 Silverleaf counts the cheapest 20 units listed. Rows say when not enough is listed.
- **Items with no listings** show "none listed", and are not treated as free.
- **Searches:**
  - They go one at a time, at most one every 0.7 s, and wait for the client's throttle.
  - A search that doesn't answer within 8 s is retried twice, then skipped.
  - The queue pauses while you're on Blizzard's tabs and is cleared when the AH closes.
- **Manual mode:** if the client ever blocks automated searches, the addon switches to it and each **Refresh shown** click sends the next search.

## What the addon learns as you play

It starts from guide data (Wowhead, Conquest Capped, method.gg, wow-professions.com) and replaces it with what it sees:

| Seen in game | Learned |
|---|---|
| A writ in your bags | Its quest ID (for "done today") |
| Turning in a writ | Reputation gained, customer, zone, coin pouch |
| Opening a coin pouch | Money from it, averaged per tier |
| A profession vendor at the camp | Recipe list, Favor costs, reputation gates, known recipes |
| An AH full scan, bags, vendors | Item IDs, matched by name |

Learned data is account-wide (`VlaskyCommerceDB`). Turn-ins and the pouch queue are per character (`VlaskyCommerceCharDB`).

To get the most from it:
1. Open each profession vendor at your camp once.
2. Run a **Full scan** at the AH.

Name matching uses English item names, so other client languages will learn fewer item IDs.

## Slash commands

| Command | What it does |
|---|---|
| `/vcomm` | Open or close the window |
| `/vcomm writs` | Today's writ summary |
| `/vcomm rep` | Supply-faction standing and the faction ID found |
| `/vcomm prices` | Stored prices for this AH and the last full scan time |
| `/vcomm validate` | Check the built-in item IDs against item names |
| `/vcomm minimap` | Show or hide the minimap button |
| `/vcomm debug` | Toggle debug messages |
| `/vcomm help` | List commands |

## Known gaps

- **Faction IDs:**
  - The faction IDs are first guessed as 2586 (ACA) and 2587 (DSL), then checked by name.
  - If the guess is wrong, the addon searches the reputation list and the ID range.
  - `/vcomm rep` shows what it found.
- **Artisan crates:** their Favor is not confirmed and shows `?`.
- **Missing recipes:** a few are missing from the guide list (for example two 270-Favor Engineering recipes). They appear after you open the vendor.
- **Phoenix Pants:** the guide puts it in Alterac Mountains. A real turn-in updates the zone if that's wrong.
- **Testing:** the addon has been tested outside the game (see the repository README). It has not yet been tested in a live session.
