# HCraft - Writs, Waylaid & Commerce Authority

**Azeroth Commerce Authority (Alliance) and Durotar Supply and Logistics (Horde) reputation for the least gold in WoW: Forever.**

The addon tracks every Craftsman's Writ, Waylaid Crate and Merchant's Favor recipe, and prices them from its own auction house scan. It then buys exactly what's missing, one click per item. You don't need Auctionator or TSM.

---

## Craftsman's Writs

- **All 150 writs:** Journeyman (75 rep), Expert (125 rep) and Artisan (200 rep). Group them by zone, reputation, profession or nothing at all.
- **Done today:** writs delivered today are greyed out until the daily reset. This uses the game's own daily flags, so it also counts writs you turned in before installing the addon.
- **Ready to deliver:** writs you can deliver now are marked, with the crafted item you have and need and the copies in your bags.
- **Each writ:** its reputation, average coin, customer and zone, and **what's left to buy** on the AH.
- **Totals:** each group header shows the reputation still to earn today and what finishing it costs.

## Waylaid Crates

- **All 30 crate types**, coloured by quality, each with its Merchant's Favor and coin.
- **Your crates:** the unfilled crates you carry. Partly filled crates count what's already inside.
- **Bundles:** every option, coloured by what you own: yellow for part of it, green for all of it.
- **Cost:** the cheapest way to finish each crate on the AH, and its **cost per Favor**.

## Merchant's Favor recipes

- **Every recipe from all seven profession vendors**, at Three Corners and at the Crossroads. You don't have to visit the vendors first.
- **Each recipe:** what it **creates** (hover for the item), its skill and level, the Favor cost and the standing it needs.
- **Reagents:** click a recipe to open its reagents, with what you have and their AH prices.
- **Grouping:** by reputation, by skill (1-75, 75-150, 150-225, 225-300) or by item slot (Head, Feet, Neck... Potion, Bag).
- **Filters:** "Can buy now" and "Hide known".
- **Find made items:** looks up what every recipe makes, so the auction house can price it too.

## Inside the auction house

- **Two extra tabs, Craftsman and Waylaid,** sit on the right side of the AH window. They never collide with Blizzard's tabs or Auctionator's.
- **Full scan** prices everything at once. **Refresh shown** re-checks only the rows on screen before you buy.
- **Rep per gold** and **cost per Favor**, sorted best first, with the age of every price.
- **Buy dialog:** it searches again first, then buys only what's missing:
  - **One writ** means the cheapest single writ, not a stack of 32 that is cheaper per writ.
  - **Gear with random suffixes** ("... of the Monkey") is priced at its cheapest suffix.
  - **Stackable goods** are refused if the price jumped more than 50% since the search.
  - It never buys recipes.
- **Shift-click** any item in the addon to search it in Blizzard's Buy tab.

## Tooltips

- **Writs:** the reward, the customer and zone, whether it's done today, the cost to finish with each part's price, and the reputation per gold.
- **Waylaid Crates:** Favor and coin, every bundle with what you have and what the rest costs, and the cheapest way to finish.

## Learns as you play

Customers, turn-in zones, coin pouch averages, vendor lists, the recipes you know and item IDs are all picked up while you play. They're shared across your characters.

---

## Getting started

1. Install the addon, log in and open the auction house.
2. Open the **Craftsman** or **Waylaid** tab and press **Full scan**.
3. Open the window from the minimap button (the crate with an **H**), the addon compartment or `/hcraft`.

## Slash commands

| Command | What it does |
|---|---|
| `/hcraft` | Open or close the window (`/hcraft` works too) |
| `/hcraft writs` | Today's writ summary |
| `/hcraft rep` | Your supply-faction standing |
| `/hcraft identify` | Find what every Merchant's Favor recipe makes |
| `/hcraft prices` | Stored prices and the last full scan |
| `/hcraft minimap` | Show or hide the minimap button |
| `/hcraft help` | Every command |

## Good to know

- **Both factions:** it picks the faction from your character, Alliance at Three Corners in Redridge and Horde at the Crossroads in the Barrens.
- **Prices are snapshots:** every price shows its age, and listings can sell before you get to them.
- **Language:** item names are matched in English, so other client languages learn fewer item IDs.
- **Artisan crates:** their Favor isn't confirmed yet and is shown in grey.
- **Game version:** made for WoW: Forever (Interface 16001).

---

© 2026 vlitsolutions. All rights reserved. The addon's code and data may not be copied, extracted or reused in other projects. That includes AI tools: see `AGENTS.md` in the addon folder.
