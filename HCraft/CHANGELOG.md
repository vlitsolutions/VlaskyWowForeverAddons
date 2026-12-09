# HCraft changelog

What changed in each version, newest first. Versions 0.1.0 to 0.1.5 were called VlaskyCommerce, and 0.1.6 to 0.1.7 HClerk.

## 0.5.2 - 2026-12-10

### Added
- Three more writ customers, with their map spots, from Wowhead's quest data: Imperial Plate Chest goes to the Injured Soldier in the Eastern Plaguelands, Huge Thorium Battleaxe to the Cenarion Hold Berserker in Silithus, and Frostsaber Boots to Blixxrak in Winterspring. 147 of the 150 writs now name their customer; Darkrune Gauntlets, Tranquil Mechanical Yeti and Cenarion Herb Bag are still unknown.

## 0.5.1 - 2026-12-10

### Added
- The quest IDs of You're Hired! and Special Deliveries, from Wowhead. Every character now shows where it is in the supply quests right away, also on non-English clients and for quests done before HCraft knew them.
- The new reagents of the 128 reputation recipes the December 8 hotfixes changed, from Wowhead: Tailoring 60, Leatherworking 29, Blacksmithing 27, Enchanting 8 and Engineering 4. The Recipes tab's costs are right before you log in, and many cloth recipes no longer need Greater Astral or Greater Nether Essence.

### Changed
- Built-in recipe data read since the hotfixes now also wins over your own readings from before them. A recipe HCraft reads again in game after login still replaces it.
- Reagents that had no name in the built-in data have one.

## 0.5.0 - 2026-12-09

For the WoW: Forever hotfixes of December 8, 2026.

**Updating from 0.4.x:** HCraft clears the reputation and coin pouch values it learned under the old writ rules, once. Your next writ of each tier sets them again.

### Added
- Writs are one-time quests now, and HCraft follows: a check marks the orders this character has done, and a cross marks a copy you carry of an order you've done (sell it, or rewrite it with a Forger's Quill). "Done" comes from the game's completed quests, so writs turned in before you installed HCraft count too.
- Level limits: Expert writs need level 20 and Artisan writs 35. A writ above your level shows the level it needs in red and is greyed out. Ready counts and `/hcraft way` skip it, and the buy dialog says so.
- The two quests after the Shipping Label: You're Hired! (3 more crates for 3,000 reputation, 25 Favor and a Sealed Journeyman's Writ) and Special Deliveries (3 writs for 4,000 reputation, 30 Favor and a sealed writ of your choice). The minimap tooltip shows where you are in all three, with progress. The window header says when one is ready to hand in, and `/hcraft writs` lists the open ones.
- "Hide done" in the Writs tab and the AH Craftsman tab. The AH tab starts with done orders hidden.

### Changed
- Writ reputation is 175 / 225 / 300 (was 75 / 125 / 200), and coin pouches pay more (up to 1g / 2g 50s / 6g). The reputation filter picks a tier.
- The minimap tooltip shows how many writs this character has done (of 150), copies that need a higher level, and spare copies. The daily reset timer is gone from the minimap and the window header.
- The AH Craftsman tab's reputation total counts only writs you can still deliver.
- `/hcraft writs` prints writs done on this character, today's turn-ins, writs ready, writs that need a higher level, and spare copies.
- The Forger's Quill and Shipping Label tooltips say what they're for now.
- Recipe reagents: the hotfixes made many reputation recipes much cheaper to craft. HCraft reads every recipe again after login, and a reading taken since the change replaces older data, built-in or your own, if it has an item ID for every reagent. Hovering a recipe or opening your profession window refreshes it too.
- The Recipes tab's level column uses the made item's own level from the game, and the guide's only until the game has loaded the item.

### Fixed
- 0.4.1 could learn a false reputation bonus from the new writ rewards (175 measured against the old 75 looks like +133%) and add it to the other tiers and to receipts. That bonus is cleared, and a reward far from the value HCraft knows now counts for its tier without becoming a bonus.

### Known gaps
- The quest IDs of You're Hired! and Special Deliveries aren't built in yet. HCraft recognises the quests by their rewards when you see one, and on English clients finds the ones you've done by name. Until then, a step you may have done reads "if not done yet".
- Blizzard didn't list which recipes got cheaper. Until HCraft reads a recipe again, within a minute of logging in, the Recipes tab shows the reagents read before the change.

## 0.4.1 - 2026-12-09

### Added
- HCraft reads full scans that other addons ask for. Many auction addons scan as soon as the AH opens, and their scans now price HCraft's items too, without pressing Full scan.

### Changed
- Full scan waits 30 seconds for an answer, not 60. If none comes, the status line says why and the open tab searches the rows on screen instead. The first time in a session, a chat line explains Blizzard's limit. A scan that arrives later is still read.
- After a full scan that got no answer, you can try again after 2 minutes instead of 15.
- A full scan that arrives after you close the AH is read by your next Full scan, without asking Blizzard again.

### Fixed
- Full scan stuck at "Full scan requested, waiting for the auction house...". Blizzard allows one full scan every 15 minutes for your whole account, whichever addon or character asks, and ignores the rest without an answer.
- Searches could stay at "Auction house is busy, waiting..." if the auction house's ready signal was missed. HCraft now checks again every second.
- A full scan that arrives late no longer replaces newer search prices, and an empty one no longer marks every item "none listed".

## 0.4.0 - 2026-12-09

### Added
- 23 more writ customers, from the Wowhead and Icy Veins quest databases and player reports. 144 of the 150 writs now name their customer and zone. Field Repair Bot 74A goes to Mount Hyjal.
- Waypoints to customers: Alt-click a writ in the window or the AH Craftsman tab to pin its customer on the map. 72 writs come with the customer's coordinates. HCraft remembers where you hand each writ in, and uses the map marker of a writ quest in your log. `/hcraft way` pins the nearest writ in your bags you can deliver.
- Tips for customers that are hard to find, such as the teleporter up Archmage Xylem's tower in Azshara, and Wicked Leather Bracers at Light's Hope Chapel.
- The Forged Delivery Receipt in the AH Craftsman tab: 50 reputation for the cheapest empty crate plus 15 Favor, with its reputation per gold next to the writs. Click it to buy that crate.
- Notarized Shipping Containers in your bags show as reputation waiting at the camp, in the window header, the Writs tab and the minimap tooltip. Receipts, Forger's Quills and a Shipping Label in your bags are counted too, and their tooltips say what they do.
- A writ you already delivered today shows how a Forger's Quill can turn it into another order.
- Each crate's Merchant's Favor is learned from your own turn-ins. A doubled payout from the Performance Bonus perk doesn't count. Your first Artisan crate confirms that tier's values.

### Changed
- Reputation is per character: the amount this character got for its last writ of that tier. A bonus such as the Diplomat perk or the Human racial is added to the guide values of the other tiers and to receipts.
- Zone names are shown in your client's language.

### Fixed
- Apprentice Textiles: players report that the crate won't take 40 Linen Cloth. HCraft no longer suggests that bundle as the cheapest or buys it; it's greyed out with a cross.

### Known gaps
- Six writs have no known customer yet: Imperial Plate Chest, Darkrune Gauntlets, Huge Thorium Battleaxe, Tranquil Mechanical Yeti, Cenarion Herb Bag, and Frostsaber Boots (somewhere in Winterspring). Your own turn-ins fill them in.
- Two customers come from one player's report each, Gordok Ogre Suit and Heavy Scorpid Helm; their tooltips say so.

## 0.3.1 - 2026-11-28

### Changed
- The buy dialog has two buttons with their prices on them: Buy Writ and Buy Item, or Buy Crate and Buy Bundle for a crate. One click buys at that price; there's no Confirm step any more.
- Stackable goods are bought at once if the auction house's price isn't above the button's. If it is, nothing is bought, the button shows the new price, and a second click buys at it.
- Writs, gear and crates are bought one per click. If you need more than one, the button shows how many are left.

### Added
- Shift-click an item's line in the buy dialog to search for it in Blizzard's Buy tab.

### Removed
- Buy all and the separate Confirm button.

### Fixed
- WoW blocked purchases ("Interface action failed because of an AddOn"). The purchase is now the first thing a click does, as WoW requires.
- Writ, gear and crate prices from a search were far too low. The auction house shows identical auctions as one row ("x14"), and the row's price is for each one, not for all of them. The buy dialog no longer shows "x14" as if it were buying a stack.

## 0.3.0 - 2026-11-28

**Updating from 0.2.x:** restart WoW once. `/reload` doesn't load the new language files.

### Added
- The interface in German, French, Spanish and Russian. Latin American Spanish clients use the Spanish text. Korean, Chinese and Portuguese clients get English for now.
- Item, crate, recipe, faction, currency and standing names come from the game, in your client's language.

### Changed
- The full name is now HCraft - Writs, Waylaid & Commerce Authority Broker. In game it's still listed as HCraft.
- Buttons grow to fit a longer label.
- Reagent lists use the built-in data read from the profession windows, rather than a recipe's tooltip, which can be less exact. Your own profession window still comes first.

### Fixed
- HCraft now works on non-English clients. Finding the supply faction, reading your profession window, spotting crates in your bags and searching the auction house went by English names, so they failed there. They now go by item, spell or faction ID, or use the client's own names.
- `/hcraft validate` compares item names only on an English client, so other clients no longer see every item flagged.

### Known gaps
- Writ customers, turn-in zones and camp names are still in English.

## 0.2.1 - 2026-11-28

### Added
- All 312 supply-camp recipes know what they make and their reagents from the start, read from the profession windows. The Recipes tab shows them without a vendor visit or a profession window. 22 of the recipes are enchants, which make no item.
- 954 item IDs built in, 319 more than before.

## 0.2.0 - 2026-11-28

**Upgrading from VlaskyCommerce or HClerk:** delete the old `Interface\AddOns\VlaskyCommerce` folder and restart WoW. Everything learned about items and recipes is built in. Prices come back after one AH full scan, and the window size and minimap button position start over.

### Changed
- The addon is called HCraft everywhere: the AddOns list, its folder, its saved data and the `/hcraft` command. The old `/vcomm` still works.

### Removed
- `/hclerk`. Use `/hcraft`.

## 0.1.7 - 2026-11-28

### Added
- 635 item IDs built in (276 more), many of them items that Favor recipes make, and the details of 45 recipes.

### Fixed
- Forever's recipe tooltips are read correctly. They show "Retrieving item information" while the made item loads, and the addon read them too early, so most recipes never got their reagents. They're now read again once loaded.

## 0.1.6 - 2026-11-27

### Changed
- New name: HClerk - Writs, Waylaid & Commerce Authority, with a `/hclerk` command next to `/vcomm`. The folder and saved data kept the old name, so nothing was lost.
- The minimap button is the game's Waylaid crate icon with a gold "H" on it. The addon compartment uses a crate icon too.
- The window opens 1060 wide, enough for every Writs column.

## 0.1.5 - 2026-11-27

### Added
- **Find made items** (a Recipes tab button, or `/vcomm identify`) looks up the item each recipe makes. Every match is checked by name.

### Changed
- Money looks the way Blizzard's auction house shows it: silver and copper always (zeros too), each in its own slot, with gold to their left. Numbers use the game's number font.
- Every recipe opens like an accordion: its reagents, the mats total, the recipe on the AH and its vendor. AH prices only show there. Hovering a recipe shows the recipe, and hovering Creates shows the made item.
- Artisan Favor that isn't confirmed yet is grey, without a trailing "?".

### Fixed
- The status check in tables no longer shows as "...".

## 0.1.4 - 2026-11-27

### Added
- Recipes tab: a Creates column (the made item) and Mats (the AH cost of one craft). Click a recipe to see its reagents: what one craft needs, what you have and the AH price.
- Group recipes by reputation, skill bracket (1-75 to 225-300) or the made item's slot.
- What recipes make and need comes from your profession window, the recipe's spell or its tooltip, so no vendor visit is needed.
- All seven recipe vendor lists (330 items) built in.
- Shift-click an item in the addon's tabs to search for it in Blizzard's Buy tab.
- Writs delivered today are greyed out, and Favor amounts get the Merchant's Favor icon.
- 8 more writ turn-in zones.

### Changed
- Gear with random suffixes ("of the Monkey") is searched by name and priced at its cheapest suffix.
- Writs and gear are priced and bought per listing: one writ costs the cheapest single listing, not its share of a cheaper stack of 32.
- Money columns line up gold, silver and copper.

### Removed
- The recipe column, recipe cost and recipe buying in the AH tabs.

### Fixed
- "Delivered today" for the one writ whose quest ID breaks the usual pattern.

## 0.1.3 - 2026-11-27

### Added
- A buy dialog: click a row in an AH tab. It searches every part again, then offers Buy all, Buy writ or crate, and Buy item or cheapest bundle, one AH purchase per click. Buying a stackable item is refused if the AH quotes more than 50% above the searched price.
- Group totals: the rep and cost to finish the writs not delivered today, and the Favor and cost to fill each crate tier.
- Coin icons on money.
- Crate names in their item quality colour, the Crate column sorted by quality then Favor, and icons on every bundle item.
- Hover an item cell for that item's game tooltip.
- More item IDs: classic crafted items and recipes, each used only once the game confirms its name, and Forever's crates.
- Writ turn-in zones are learned from the quest's map marker.

### Changed
- While one of the addon's AH tabs is open, Blizzard's AH view is hidden. Closing the tab brings it back.
- AH searches are sent the way Blizzard's Buy tab sends them.

## 0.1.2 - 2026-11-27

### Fixed
- Writs delivered today show as delivered, even ones turned in before installing the addon or while it wasn't running. Every writ's quest ID is now known in advance and checked against the quest's name at login.

## 0.1.1 - 2026-11-27

### Added
- Tooltips on Craftsman's Writs and Waylaid Crates, in bags, on the AH and in chat links. Writs show rewards, status, the cost to finish with the price age, each part's price and rep per gold. Crates show Favor, coin, each bundle's missing cost, the cheapest finish and cost per Favor.
- A log in the saved data, with `/vcomm log`, `diag` and `save`.

### Changed
- The AH tabs moved to a column on the right side of the AH window, so they no longer cover other addons' tabs, such as Auctionator's. Clicking any bottom tab hides the addon's panel.
- Prices are saved per faction, since Forever reports an empty realm name.

### Fixed
- Tables could say "No writs match" while listing 150 writs. They now lay out once the window has a size.

## 0.1.0 - 2026-11-27

First version, for the Azeroth Commerce Authority (Alliance) and Durotar Supply and Logistics (Horde).

- A minimap button and addon compartment entry, with a summary on hover: standing, Merchant's Favor, rep today, and writs delivered, ready and waiting.
- **Craftsman's Writs** tab: all 150 writs, grouped by zone, rep or profession, with filters for rep, zone or continent, profession and writs in your bags.
- **Waylaid Crates** tab: Favor, coin and bundle progress.
- **Recipes** tab: Merchant's Favor recipes by profession and reputation gate, from your vendor visits.
- AH tabs **Craftsman** and **Waylaid**: a full scan and targeted searches, costs from the listings with their age, rep per gold and cost per Favor.
- Learns writ quest IDs, customers, zones, rep, coin-pouch money, recipe costs and item IDs as you play.
