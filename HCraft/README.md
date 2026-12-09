# HCraft - Writs, Waylaid & Commerce Authority Broker

Formerly VlaskyCommerce. Since 0.2.0 the folder, the saved data and the command are all HCraft (`/hcraft`; the old `/vcomm` still works).

**Upgrading from VlaskyCommerce:** delete the old `Interface\AddOns\VlaskyCommerce` folder (two copies would both add their tabs and buttons) and restart WoW, since a new addon folder is only seen after a restart. Everything the old version learned about items and recipes is built into HCraft. Prices come back with one AH full scan; the window size and minimap position start over.

A helper for the WoW: Forever supply factions, **Azeroth Commerce Authority** (Alliance) and **Durotar Supply and Logistics** (Horde). It tracks Craftsman's Writs, Waylaid Supply Crates and Merchant's Favor recipes, and prices them on the Auction House.

The addon picks the right faction from your character. Alliance characters see Three Corners (Redridge) and its vendors; Horde characters see the Crossroads (Barrens).

What changed in each version is in [CHANGELOG.md](CHANGELOG.md).

## Install

Copy the `HCraft` folder to:

```
World of Warcraft\_forever_\Interface\AddOns\HCraft\HCraft.toc
```

The `.toc` must sit directly inside `AddOns\HCraft\`. The addon targets Interface **16001** (Forever 1.60.1). After a Forever patch the number may change. Until the addon is updated, tick "Load out of date AddOns".

## Opening it

- **Minimap button** (a Waylaid crate with an **H** on it):
  - Left-click opens the window.
  - Right-click opens it on the Waylaid Crates tab.
  - Drag to move the button around the minimap.
  - Hovering shows a summary: standing, Favor, reputation gained today, how many writs this character has done (of 150) and handed in today, writs ready in your bags (with the rep each gives and the turn-in zone), copies you need a higher level for or have already done, sealed writs, and the one-time supply quests until they're done.
- **Addon compartment:** the same entry is in the minimap's addon menu.
- **Slash command:** `/hcraft` (the old `/vcomm` works too).

The window opens 1060 wide, enough for every Writs column (drag the corner to resize it). Its header shows your standing and progress, Merchant's Favor and reputation gained today, plus reputation waiting in your bags: Notarized Shipping Containers, a Shipping Label, or a supply quest that's ready to hand in. It also has a **Waypoint to camp** button.

## Window tabs

### Craftsman's Writs

All 150 writs: 45 Journeyman (175 rep), 60 Expert (225 rep, from level 20) and 45 Artisan (300 rep, from level 35). Since the December 8, 2026 hotfixes every writ is a **one-time quest**: each order counts once per character. 144 of them name their customer and zone, and 72 come with the customer's map coordinates, from player reports and the Wowhead and Icy Veins quest databases. Still unknown: the customers of Imperial Plate Chest, Darkrune Gauntlets, Huge Thorium Battleaxe, Tranquil Mechanical Yeti and Cenarion Herb Bag, and the Frostsaber Boots customer in Winterspring. Your own turn-ins fill them in.

**Grouping and filters:**
- **Group** by zone (Kalimdor first, then the Eastern Kingdoms), reputation tier, profession, or none. Each group header shows the rep, how many writs this character has done and how many are ready, and a **to do** total: the reputation from the writs not done yet and what finishing them costs on the AH.
- **Filters:**
  - reputation tier (175 / 225 / 300);
  - zone or a whole continent;
  - profession;
  - search (order, customer or zone);
  - "Hide done";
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

Status icons: ✓ means this character has done the order, `!` means it's ready in your bags, a cross means you carry a copy of an order you've already done (sell it, or rewrite it with a Forger's Quill), and a red number is the level an order needs (Expert 20, Artisan 35). **Done writs and writs above your level are greyed out** (here and in the AH Craftsman tab); they keep their place in the list.

"Done" comes from the game's own record of completed quests, so it also covers writs you turned in before installing the addon. Each writ's quest ID follows from its item ID (quest = item − 169,800). The addon checks each one against the quest's name in game and logs any that don't match.

**Shift-click** works like shift-clicking an item in your bags: the item under the cursor (or the writ) goes into the chat line you're typing, or, with the auction house open, into its search: Blizzard's Buy tab opens and searches that name. Ctrl-click links the crafted item.

**Alt-click** a writ (here or in the AH Craftsman tab) to put the game's map pin on its customer and track it. The spot comes from, best first:
- where you handed that writ in yourself;
- the built-in coordinates;
- the marker the game puts on the map for a writ quest in your log. A few markers are reported wrong (Wicked Leather Bracers), so those writs don't use theirs.

Some customers come with a tip in the tooltip and in chat, such as the teleporter up Archmage Xylem's tower in Azshara. `/hcraft way` pins the nearest writ in your bags you can deliver.

**Reputation** is per character. It shows green once this character has turned in a writ of that tier: the amount it got, with any bonus. A bonus seen on one tier (the Diplomat perk, the Human racial) is added to the guide values of the others. A reward far from the expected value (when Blizzard changes the rewards, say) is kept for its tier but isn't read as a bonus.

A copy of an order you've already done can't be handed in again, but a **Forger's Quill** (15 Favor at Honored) rewrites it into another order of its tier; its tooltip says so. The summary line also counts Notarized Shipping Containers waiting in your bags.

Hovering an **item cell** (the crafted item, a writ or crate price, a bundle, what a recipe makes, a reagent) shows that item's own game tooltip. Hovering anywhere else in the row shows the addon's summary.

**Money columns line up** the way Blizzard's auction house shows prices: silver and copper are always shown, zeros too, each in its own slot, and gold sits to their left when there is any. So "1g 20s 0c", "45s 10c" and "3s 0c" sit unit under unit. Digits use the game's number font, as Blizzard's prices do, and so do the reputation, Favor, skill and count columns. Grey = old prices, red = older than a day, `*` = fewer listed than you need, `+` = part of it isn't priced.

### Waylaid Crates

All 30 crate types, grouped by tier, with filters for tier, goods, "Only crates I carry" and "Only bundles I can fill". Crate names show their **item quality colour** (white crates pay less than green ones), and sorting on the Crate column orders by quality, then Favor. Each tier header totals the Favor and what filling every crate would cost.

**Columns:**
- Favor (with the Merchant's Favor icon) and coin per crate;
- unfilled crates in your bags;
- each bundle option with its item icon, coloured by what you own;
- the cheapest way to finish a bundle on the AH.

**Colors:**
- **yellow**: you have part of the bundle;
- **green**: you have all of it;
- **blue ✓ + count**: sealed crates in your bags, ready for Marcy Baker or Dokimi.

Partly filled crates count the progress already inside them.

**Favor per crate** comes from the guides until you hand a crate in. After that, HCraft uses what your own turn-ins paid: the lowest of the last five, so a doubled payout from the Performance Bonus perk doesn't count. Crates of the same tier and goods you haven't handed in yet take that value too. This is how the Artisan values get confirmed: they're grey until then.

**Apprentice Textiles:** players report that the crate won't take 40 Linen Cloth. That bundle is greyed out with a cross and never suggested; use Light Leather.

Each crate's tooltip also reminds you that a **Forged Delivery Receipt** turns it into reputation instead of Favor.

### Recipes

Every Merchant's Favor recipe of the seven profession vendors (330 items, 312 recipes).

- **Columns:** the recipe, what it **creates** (icon and name), profession, skill, the made item's level, Favor cost and the standing it needs.
- **Hover:** the recipe shows the recipe's own tooltip; the Creates cell shows the made item's.
- **Every recipe opens like an accordion:** click it and its reagents open under it, each with its icon, what one craft needs, what you have (bags and bank) and its AH price. Then come the mats total for one craft, the recipe's own AH price and the vendor that sells it. Click again to close it; "Open all" opens every recipe. AH prices are only shown here, not on the recipe rows.
- **Find made items** (top right, or `/hcraft identify`): looks up the item every recipe makes, so Creates shows it and the AH can price it. It reads the recipe tooltips again, tries the ID step seen between recipes and what they make (often the recipe's ID minus 1), then reads the IDs right around each recipe still missing its item. Every hit is checked by name, and it only loads item data (about a minute). The summary line counts how many recipes know what they make.
- **Group by** reputation gate, **skill** (Apprentice 1-75, Journeyman 75-150, Expert 150-225, Artisan 225-300) or **item slot** (Head, Neck, Feet... and Potion, Elixir, Bag... for things you don't wear; enchants on their own). Headers count the recipes, how many you know and the Favor for the rest.
- Status: known, buyable now, or locked. Filters: "Can buy now" and "Hide known"; search matches the recipe or what it makes.

**Where the data comes from** (no vendor visit needed):
- **The recipe lists** are built in from a scan of all seven vendors (costs, skill, item IDs). Opening a vendor yourself replaces them with your own scan.
- **What each recipe makes and its reagents**, best first:
  - your **profession window**: exact item IDs for every recipe it lists, and which ones you know;
  - the **recipe's spell**, read without opening anything, when the client gives it out;
  - the **recipe's tooltip**, read by item ID after login (and whenever a recipe shows up in a tooltip): the made item's name and its "Requires A (2), B" line.
- Reputation gates come from the vendor's tooltip where it shows one, else from the guide (shown in a softer colour in the "Needs" column).
- **Recipe changes:** the December 8, 2026 hotfixes made many reputation recipes much cheaper to craft and raised their level requirements to their profession tier's. HCraft reads every recipe again after each login, and a reading taken since Blizzard's last recipe change replaces older data, the built-in data included, as long as it has an item ID for every reagent. The level column uses the made item's own level from the game.

## Auction House tabs

When the AH opens, two tabs appear in a column on the **right side** of the AH window: **Craftsman** and **Waylaid**. They sit there so they can't collide with Blizzard's tabs or other addons' tabs (such as Auctionator's) along the bottom. Clicking any bottom tab brings that view back; clicking our open tab again closes it.

**Buttons:**
- **Full scan**: one snapshot of the whole AH, the cheapest way to price everything at once. Item names seen in the scan also teach the addon item IDs (writs, recipes, crates).
  - Blizzard allows one full scan every 15 minutes **for your whole account**, whichever addon or character asks, and ignores the others without a word. Many AH addons ask as soon as the AH opens.
  - HCraft reads every full scan the client receives, whoever asked for it, so another addon's scan prices HCraft's items too.
  - If no auction list comes within 30 seconds, the status line says why and the tab searches the rows on screen instead. A list that comes later is still read. You can ask again after 2 minutes.
- **Refresh shown**: re-searches only the rows on screen, to get current prices before you buy.
- **Stop**: clears the search queue.

**Craftsman** (same filters and grouping as the writs tab), per order:
- the writ (if you don't carry one): its cheapest **single** listing;
- the missing crafted items;
- the total you'd pay (the writ and the items; recipes aren't counted or bought);
- **reputation per gold**, sorted best first;
- the price age.

Orders this character has done are hidden ("Hide done"; untick it to buy copies for another character or a Forger's Quill), and the reputation total counts only the writs you can still deliver. Writs above your level are greyed out. The buy dialog says when an order is done or needs a higher level, but still lets you buy it.

At the top (when no filter narrows the list), the **Forged Delivery Receipt** row prices the other way to buy reputation: a receipt (15 Favor at Friendly, from the Uncertified Scribe at your camp) on the cheapest empty Waylaid Crate on the AH gives 50 reputation (with your bonus), with no daily limit. It shows that crate's price and the reputation per gold, so you can compare it with the writs. It's greyed out until you're Friendly.

**Waylaid**, per crate:
- Favor (with its icon) and coin;
- the crate (if you don't carry one);
- the cheapest bundle to finish, and its cost;
- the total, and cost per Favor.

**Blizzard's view:** while one of our tabs is open, Blizzard's Buy (or Sell / Auctions) view is switched off with Blizzard's own display-mode call, and no Blizzard tab shows as selected. Clicking our open tab again brings the previous view back; clicking a Blizzard or other addon tab shows that view.

**Buying:** click a row in either tab to open the buy dialog. It searches every part again first ("Prices searched just now"), then shows two buttons with their prices on them:
- **Buy Writ** and **Buy Item** (Craftsman);
- **Buy Crate** and **Buy Bundle**, the cheapest bundle to finish the crate (Waylaid);
- **Buy Crate** for the receipt row: the cheapest empty crate, from the eight cheapest searched again.

A click buys at the price on the button straight away. WoW allows one AH purchase per click. The dialog never buys recipes.
- **Writs, gear and crates** are sold one per auction. The AH shows identical auctions as one row ("x7"), but each one is still bought separately: a click buys one, at that row's price. If you need more than one, the button says how many are left.
- **Stackable goods** (herbs, cloth, potions) are bought all at once. The AH first quotes its current price. If that isn't more than the button showed, the purchase goes through at once. If it is, it's cancelled and the button shows the new price, so a second click buys at that price. HCraft never pays more than the button showed.

After each purchase the item is searched again, so the button shows the next price. Bought items arrive in your mailbox.

If WoW ever blocks a purchase ("Interface action failed because of an AddOn"), the dialog says so. Shift-click the item's line in the dialog to search for it in Blizzard's Buy tab, and buy it there.

**How prices are handled:**
- **Prices are snapshots.** Every price shows its age. Prices older than 2 hours are marked stale and older than 24 hours old. Listings can sell before you get to them, so check before buying.
- **Costs follow how the AH sells.** Stackable goods sell per unit, so 20 Silverleaf costs the cheapest 20 units listed. Writs, gear and crates sell one per auction at the price the row shows, so three writs cost the three cheapest ones. Rows say when not enough is listed.
- **Gear with random suffixes** ("Wild Leather Helmet of the Monkey") has one AH entry per suffix. It's searched by name, the way Blizzard's search box does, and priced at its cheapest suffix. The full scan already counts every suffix.
- **Items with no listings** show "none listed", and are not treated as free.
- **Searches:**
  - They go one at a time, at most one every 0.7 s, and wait for the client's throttle.
  - A search that doesn't answer within 8 s is retried twice, then skipped.
  - The queue pauses while you're on Blizzard's tabs and is cleared when the AH closes.
- **Manual mode:** if the client ever blocks automated searches, the addon switches to it and each **Refresh shown** click sends the next search.
- A refresh ends with one log line (searches sent, waits for the AH throttle, retries), not a line per wait.

## Item tooltips

Hovering a **Craftsman's Writ** anywhere (bags, the AH, chat links) adds:
- rewards: reputation and average coin (your own average once you've turned some in);
- the customer, zone and map coordinates, a tip where there is one, and whether this character has done it, needs a higher level, has it ready, or still needs the item;
- the **cost to finish** from the last AH scan, with how long ago it was ("AH 3h ago"), then each part: the writ (if you don't carry it) and the missing crafted items with the price each. The recipe is shown as "known" or its AH price, marked "not counted";
- reputation per gold.

Hovering a **Waylaid Crate** adds its Favor and coin, then every bundle with what you have, the AH cost of the missing part and the price each, the cheapest way to finish and its cost per Favor. Sealed crates say who to hand them to; unread crates remind you to read the label.

The camp's other items explain themselves too:
- **Forged Delivery Receipt:** how it works, the cheapest crate on the AH and the reputation per gold;
- **Notarized Shipping Container:** who takes it and for how much reputation;
- **Forger's Quill:** what it rewrites;
- **Shipping Label:** the one-time 2,000 reputation and 50 Favor, and the two quests that follow it.

The window header and the minimap tooltip show containers waiting to be handed in. The minimap tooltip also counts receipts and quills.

## One-time supply quests

Since the December 8, 2026 hotfixes, Marcy Baker (Alliance) and Dokimi (Horde) give three one-time quests in a row:
1. **Shipping Label** (the label comes with your first Waylaid Crate): 2,000 reputation and 50 Favor.
2. **You're Hired!**: hand in 3 more stocked Waylaid Crates for 3,000 reputation, 25 Favor and a Sealed Journeyman's Writ.
3. **Special Deliveries**: fulfil 3 Craftsman's Writs for 4,000 reputation, 30 Favor and your choice of a Sealed Journeyman's, Expert's or Artisan's Writ. Writs done since the hotfixes count, even before you take the quest.

The minimap tooltip lists the three with what's next for each (the reputation includes your bonus) and the progress while one is in your quest log. The window header says when one is ready to hand in, and `/hcraft writs` lists the open ones.

The two new quests' IDs weren't public when 0.5.0 came out. HCraft recognises them by their rewards when the quest window shows one or it's in your log, and remembers their IDs (`/hcraft save` writes them to disk). On an English client it also finds them among your completed quests by name. Until it knows a quest's ID, a step you may already have done reads "if not done yet".

## What the addon learns as you play

It starts from guide data (Wowhead, Conquest Capped, method.gg, wow-professions.com) and replaces it with what it sees:

| Seen in game | Learned |
|---|---|
| A writ in your bags | Its quest ID (for "done") |
| Turning in a writ | Reputation gained (this character's amount per tier, and its bonus), customer, zone, where you stood (for waypoints), coin pouch |
| Handing in a sealed crate | The Merchant's Favor it paid |
| Opening a coin pouch | Money from it, averaged per tier |
| A profession vendor at the camp | Recipe list, Favor costs, reputation gates, known recipes, what recipes make and need |
| A profession window (yours or a linked one) | What each Merchant's Favor recipe makes and its reagents, by item ID; the recipes you know |
| Login | Every recipe's tooltip and spell, read by item ID: what it makes, its reagents (a reading since Blizzard's last recipe change replaces older ones), whether you know it |
| An AH full scan, bags, vendors | Item IDs, matched by name |
| Login | Candidate IDs for the crafted items and classic recipes (from the classic item database), each used only once the game reports the same name for it |
| First login on a client build | Forever's new item-ID ranges, and the IDs next to each recipe item, are read once to find crates and what recipes make |
| A suffixed name ("... of the Owl") | That the item has random suffixes, so the AH is searched by name for it |
| Login, and **Find made items** | What each recipe makes: the ID step seen in known pairs is tried for the rest, then the IDs around each recipe, each checked by name |
| A writ quest in your quest log | Its turn-in zone, from the quest's map marker |
| A zone the built-in list has no map ID for (Mount Hyjal) | Its map ID: by its name, from your turn-ins or from a quest marker |
| The quest window, your quest log, a quest turn-in | The quest IDs of You're Hired! and Special Deliveries, by their rewards |

Learned data is account-wide (`HCraftDB`). Turn-ins, the pouch queue and the reputation per tier are per character (`HCraftCharDB`).

To get the most from it, run a **Full scan** at the AH. Opening your profession windows once fills in exact reagent IDs for your professions.

**Languages:** the interface is in English, German, French, Spanish (Spain and Latin America) and Russian. Items, recipes, the supply faction and standings show the game's own names in your language, and game data is matched by ID, so HCraft works on every client language. Writ zones use the game's own zone names; writ customers and camp names are still in English. Korean, Chinese and Portuguese clients get the English interface for now.

## Slash commands

| Command | What it does |
|---|---|
| `/hcraft` | Open or close the window (the old `/vcomm` works too, with every command below) |
| `/hcraft writs` | Writ summary: done on this character, handed in today, ready, too high a level, spare copies, and the supply quests still open |
| `/hcraft way` | Map pin on the nearest writ in your bags you can deliver |
| `/hcraft rep` | Supply-faction standing and the faction ID found |
| `/hcraft prices` | Stored prices for this AH and the last full scan time |
| `/hcraft validate` | Check the built-in item IDs against item names |
| `/hcraft identify` | Find what every Merchant's Favor recipe makes (about a minute) |
| `/hcraft tip <itemID>` | Write an item's tooltip lines to the log (to check how recipe tooltips read) |
| `/hcraft minimap` | Show or hide the minimap button |
| `/hcraft log` | How many lines the log has (`/hcraft log clear` empties it) |
| `/hcraft diag` | Write a diagnostics report to the log |
| `/hcraft save` | Reload the UI so WoW writes the log and saved data to disk |
| `/hcraft debug` | Toggle debug messages |
| `/hcraft help` | List commands |

## Log

The addon keeps a log of the last 3,000 lines: its chat output, Lua errors with a stack trace, AH scans and searches, vendor scans, writ turn-ins, coin pouches and the AH tab layout. Each login starts with a session header (client build, character, addons loaded).

WoW only writes saved data to disk on `/reload`, logout or exit, so to share the log, run `/hcraft diag`, then `/hcraft save`. The log is in:

```
World of Warcraft\_forever_\WTF\Account\<account>\SavedVariables\HCraft.lua
```

`tools/read_log.py` in the repository prints it.

## Known gaps

- **Faction IDs:**
  - The faction IDs are first guessed as 2586 (ACA) and 2587 (DSL), then checked by name.
  - If the guess is wrong, the addon searches the reputation list and the ID range.
  - `/hcraft rep` shows what it found.
- **Artisan crates:** their Favor is a guess, shown in grey, until you hand one in. Its turn-in then sets it, for that crate and the others of its tier and goods.
- **Writ customers:** six are still unknown (see Craftsman's Writs). Two others come from one player's report each (Gordok Ogre Suit, Heavy Scorpid Helm); their tooltips say so.
- **Shipping Label:** both of its item IDs (280179 and 280180) are counted, since it isn't known which side has which.
- **You're Hired! and Special Deliveries:** their quest IDs aren't built in yet; HCraft learns them in game (see One-time supply quests).
- **Which recipes changed:** Blizzard didn't list the recipes the December 8, 2026 hotfixes made cheaper. The built-in reagents were read before that and are used only until HCraft reads a recipe again after login.
- **Done at a glance:** Blizzard plans to show whether a writ is done. Until then HCraft goes by the game's completed-quest flags and your turn-ins.
- **Map IDs:** the built-in ones are the classic zone maps and Riverglades. Mount Hyjal's is found by name on English clients, or learned from a turn-in or a quest marker.
- **Reputation gates at the vendor:** the first vendor scan found no reputation line in the recipe tooltips, so the gates come from the guide for now. The addon logs two recipes' raw tooltip lines per vendor visit, now with every field each line carries (a spell ID, for one), to check the wording.
- **Recipe tooltips:** the reagents line is read in the classic "Requires A (2), B" form (and a "Reagents:" list). If Forever words it differently, the profession window and the recipe spells still give exact data; `/hcraft tip <itemID>` shows a tooltip's lines.
- **Phoenix Pants:** the guide puts it in Alterac Mountains. A real turn-in updates the zone if that's wrong.
- **Full scan limit:** Blizzard doesn't say when the account's next full scan is allowed, so HCraft can't tell how long another addon's or character's scan blocks it. It asks again when you press Full scan (at most every 2 minutes) and reads any scan that arrives.
- **Realm name:** Forever reports an empty realm name, so prices are stored per faction under "Forever-Alliance" / "Forever-Horde". Characters on different rulesets share those prices.
- **Testing:** the offline tests (see the repository README) cover the logic, and the layout model behind the empty-table fix in 0.1.1. The UI still needs checking in game.
