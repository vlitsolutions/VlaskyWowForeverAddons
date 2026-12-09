-- Scenario tests for HCraft, run by run_tests.py against wow_mock.lua.
local M, ns = __mock, __ns
local passed = 0

local function check(cond, msg)
  if not cond then error("FAIL: " .. msg, 2) end
  passed = passed + 1
end

local function section(name) print("== " .. name) end

---------------------------------------------------------------------------
section("boot")
---------------------------------------------------------------------------
-- reputation: the SoD faction ID guess exists on this client
local SIDE = M.faction
local FID = SIDE == "Alliance" and 2586 or 2587
local FACTION = ns.Data.Factions[SIDE]
M.factions[FID] = { name = FACTION.name, reaction = 5, currentReactionThreshold = 3000, nextReactionThreshold = 9000, currentStanding = 4250 }
-- writ quest titles: two as on Wowhead (one has to be loaded from the server), one wrong
M.questTitles[94240] = "Craftsman's Writ: Herbalist's Gloves"
M.questTitles[94346] = "Craftsman's Writ: Runic Leather Headband"
M.questUncached[94346] = true
M.questTitles[94241] = "Some Other Quest"
-- candidate IDs from the classic item database, confirmed by the client's item name
M.AddItem(3391, "Elixir of Ogre's Strength", false)
M.AddItem(5540, "Pearl-handled Dagger", false)   -- same item; Forever writes it "Pearl-Handled"
M.AddItem(9224, "Elixir of Demonslaying", false) -- Forever's writ wants "Potion of Demonslaying"
-- a Forever crate found by reading the item ID range
M.AddItem(248712, "Waylaid Crate: Artisan Ingots", false)
M.items[248712].quality = 2
-- 0.1.0 saved prices under an empty realm name ("-Alliance"); 0.1.1 moves them
HCraftDB = { prices = { ["-" .. SIDE] = { [1] = { t = 1, total = 0, src = "old" } } }, lastFullScan = { ["-" .. SIDE] = 1 },
  -- learned under the old writ rules (before the hotfixes of December 8, 2026)
  coin = { J = { sum = 3000, n = 1 } }, writs = { [264017] = { rep = { sum = 75, n = 1 }, npc = "Short John Mithril" } },
  window = { ahWritsFilter = { group = "zone", hideDone = false } } }
-- 0.4.1 measured a new 225 Expert reward against the old 125: a fake +80% bonus
HCraftCharDB = { tierRep = { J = 82, E = 225 }, repBonus = 1.8 }
-- some items known to the client
M.AddItem(264017, "Craftsman's Writ: Lesser Troll's Blood Elixir")
M.AddItem(264118, "Craftsman's Writ: Greater Fire Protection Potion", false) -- needs loading
M.AddItem(765, "Silverleaf")
M.AddItem(2447, "Peacebloom")
M.AddItem(3388, "Lesser Troll's Blood Elixir") -- Forever's name for the classic Strong Troll's Blood Potion
M.AddItem(248682, "Waylaid Crate: Apprentice Herbs")
M.AddItem(248700, "Sealed Waylaid Crate: Expert Fabrics")
M.AddItem(248549, "Waylaid Crate")
M.AddItem(262888, "Sealed Journeyman's Writ")
M.AddItem(284584, "Coin Pouch")

M.FireEvent("ADDON_LOADED", "HCraft")
M.FireEvent("PLAYER_LOGIN")
M.Advance(3)
check(ns.db ~= nil and ns.char ~= nil, "saved variables initialised")
check(#ns.Writs:All() == 150, "150 writs (got " .. #ns.Writs:All() .. ")")
check(#ns.Data.Crates == 30, "30 crate types")
check(#ns.Data.Recipes > 290, "recipe seed list loaded (" .. #ns.Data.Recipes .. ")")
check(ns.db.factionIDs[SIDE] == FID, "faction ID found")
check(ns.U.HouseKey() == "Forever-" .. SIDE, "empty realm name falls back to Forever (" .. ns.U.HouseKey() .. ")")
check(ns.db.prices["Forever-" .. SIDE][1] and ns.db.prices["-" .. SIDE] == nil, "0.1.0 prices moved to the new key")
check(ns.db.lastFullScan["Forever-" .. SIDE] == 1 and ns.db.lastFullScan["-" .. SIDE] == nil, "0.1.0 scan time moved")
local d = ns.Reputation:Get()
check(d and d.standing == "Friendly" and d.cur == 1250 and d.need == 6000, "standing parsed")
-- the writ rules of December 8: what was learned under the old ones is dropped once
check(next(ns.db.coin) == nil and ns.db.writs[264017].rep == nil and ns.db.writs[264017].npc == "Short John Mithril",
  "old coin and reputation averages dropped, the rest kept")
check(ns.db.window.ahWritsFilter.hideDone == true and ns.db.writRules == 2, "the AH tab hides done orders")
check(ns.char.tierRep.J == nil and ns.char.tierRep.E == 225 and ns.char.repBonus == 1, "an old-size reward dropped, a new-size one kept, the fake bonus gone")
check(ns.char.writRules == 2, "migrated once per character")

---------------------------------------------------------------------------
section("writ data, filters and grouping")
---------------------------------------------------------------------------
local counts = { J = 0, E = 0, A = 0 }
local ids = {}
for _, w in ipairs(ns.Writs:All()) do
  counts[w.tier] = counts[w.tier] + 1
  check(not ids[w.itemID], "unique writ id " .. w.itemID)
  ids[w.itemID] = true
  check(w.prof ~= nil, "profession set for " .. w.itemID)
end
check(counts.J == 45 and counts.E == 60 and counts.A == 45, ("tier counts %d/%d/%d"):format(counts.J, counts.E, counts.A))

local groups = ns.Writs:Group(ns.Writs:Filter({}), "zone")
local byTitle = {}
for _, g in ipairs(groups) do byTitle[g.title] = g end
check(byTitle["Stranglethorn Vale"] and #byTitle["Stranglethorn Vale"].writs == 5, "STV has 5 writs")
check(byTitle["Stranglethorn Vale"].rep == 175, "STV is a 175-rep zone")
check(byTitle["Stranglethorn Vale"].continent == "Eastern Kingdoms", "STV is in the Eastern Kingdoms")
check(byTitle["Moonglade"] and byTitle["Moonglade"].rep == 225 and #byTitle["Moonglade"].writs == 5, "Moonglade 225 x5")
check(byTitle["Winterspring"] and byTitle["Winterspring"].rep == 300 and #byTitle["Winterspring"].writs == 6, "Winterspring 300 x6 (Frostsaber Boots, Flask of Chromatic Resistance)")
check(byTitle["Mount Hyjal"] and byTitle["Mount Hyjal"].continent == "Kalimdor", "Mount Hyjal is a Kalimdor zone (Field Repair Bot 74A)")
local unknownCustomers = 0
for _, w in ipairs(ns.Data.Writs) do if not w.npc then unknownCustomers = unknownCustomers + 1 end end
check(unknownCustomers == 3, "only 3 writs without a known customer (" .. unknownCustomers .. ")")
check(ns.Writs:Get(264139).npc == "Kaylaena Springwhisper" and ns.Writs:Get(264076).npc == "Mukomonji", "the customers found in Dec 2026 are built in")
check(ns.Writs:Get(264129).npc == "Injured Soldier" and ns.Writs:Get(264131).zone == "Silithus" and ns.Writs:Get(264151).npc == "Blixxrak"
  and ns.Data.WRIT_SPOTS[264151], "the customers from Wowhead's quest data (Dec 10), with their spots")
check(byTitle["Alterac Mountains"] and #byTitle["Alterac Mountains"].writs == 6, "Alterac has 6 writs incl. Ogre's Strength")
-- Kalimdor groups sort before the Eastern Kingdoms
local firstEK, lastKal
for i, g in ipairs(groups) do
  if g.continent == "Kalimdor" then lastKal = i end
  if g.continent == "Eastern Kingdoms" and not firstEK then firstEK = i end
end
check(lastKal < firstEK, "Kalimdor zones listed first")
check(#ns.Writs:Filter({ rep = "A" }) == 45, "Artisan filter")
check(#ns.Writs:Filter({ rep = "J", zone = "continent:Kalimdor" }) == 15, "Journeyman in Kalimdor = Ashenvale+Stonetalon+Thousand Needles")
check(#ns.Writs:Filter({ zone = "Stranglethorn Vale" }) == 5, "zone filter")
check(#ns.Writs:Filter({ prof = "Engineering", rep = "E" }) == 12, "profession + tier filter")
check(#ns.Writs:Filter({ search = "kixxle" }) == 5, "search by customer")
local repGroups = ns.Writs:Group(ns.Writs:All(), "rep")
check(#repGroups == 3 and repGroups[1].key == "rep:J", "group by reputation tier")
-- level limits since December 8: Expert orders need 20, Artisan 35
do
  local Wr, V = ns.Writs, ns.UI.WritView
  local expert, artisan, journey = Wr:Get(264069), Wr:Get(264118), Wr:Get(264017)
  M.level = 25
  check(Wr:LevelOK(expert) and not Wr:LevelOK(artisan) and Wr:LevelOK(journey), "level 25: Expert yes, Artisan not yet")
  check(not Wr:CanDeliver(artisan) and V.Dim(artisan) and V.Status(artisan):find("35", 1, true), "the Artisan order is greyed out and shows the level it needs")
  M.level = 60
  check(Wr:CanDeliver(artisan) and not V.Dim(artisan), "level 60: every order")
  -- filters saved by 0.4.x held the reputation number; they become the tier
  local old = { rep = 125 }
  V.FilterBar(UIParent, old, function() end)
  check(old.rep == "E", "a saved 125-rep filter becomes the Expert filter")
end

---------------------------------------------------------------------------
section("bags: writs, crafted items, crates")
---------------------------------------------------------------------------
M.SetBag(0, {
  [1] = { itemID = 264017, count = 1, questID = 70001 },
  [2] = { itemID = 3388, count = 1 },
  [3] = { itemID = 248682, count = 1, tooltip = { "Silverleaf: 12/20" } },
  [4] = { itemID = 765, count = 8 },
  [5] = { itemID = 248700, count = 1 },
  [6] = { itemID = 248549, count = 2 },
  [7] = { itemID = 262888, count = 3 },
})
M.FireEvent("BAG_UPDATE_DELAYED")
M.Advance(1)
local stv = ns.Writs:Get(264017)
check(stv.questID == 70001, "quest ID learned from the bag item")
check(ns.Items:GetID("Lesser Troll's Blood Elixir") == 3388, "crafted item ID built in from the writ data")
check(ns.Writs:HaveItemCount(stv) == 1, "crafted item counted")
local herbs, fabrics
for _, c in ipairs(ns.Data.Crates) do
  if c.short == "Apprentice Herbs" then herbs = c end
  if c.short == "Expert Fabrics" then fabrics = c end
end
local hs = ns.Crates:Status(herbs)
check(hs.unfilled == 1, "unfilled crate counted")
check(hs.options[2].have == 20 and hs.options[2].state == "full", "partial fill (12) + bags (8) = full Silverleaf")
check(hs.state == "full", "crate state full")
check(ns.Crates:Status(fabrics).sealed == 1 and ns.Crates:Status(fabrics).state == "sealed", "sealed crate detected")
local cs = ns.Crates:Summary()
check(cs.sealed == 1 and cs.sealedFavor == 30 and cs.unread == 2 and cs.fillable == 1, "crate summary")
local s = ns.Writs:Summary()
check(s.ready == 1 and s.readyRep == 175 and s.sealed.J == 3, "writ summary in bags")

---------------------------------------------------------------------------
section("unnamed order resolves from item data")
---------------------------------------------------------------------------
-- 264118 has a name in data now; simulate a later-unknown order by clearing it
local gfp = ns.Writs:Get(264118)
check(gfp.name == "Greater Fire Protection Potion", "artisan writ named from data")

---------------------------------------------------------------------------
section("turn-in learning: rep, zone, customer, coin pouch")
---------------------------------------------------------------------------
M.questTitles[70001] = "Craftsman's Writ: Lesser Troll's Blood Elixir"
M.questID = 70001
M.npc = "Short John Mithril"
M.zone = "Stranglethorn Vale"
M.questRewards = { 284584 }
M.FireEvent("QUEST_ACCEPTED", 70001)
M.FireEvent("QUEST_COMPLETE")
M.FireEvent("QUEST_TURNED_IN", 70001, 0, 0)
M.factions[FID].currentStanding = 4425
M.FireEvent("UPDATE_FACTION")
M.Advance(1)
check(ns.Writs:IsDone(stv) and ns.Writs:DoneToday(stv), "the writ is done for good, and counted today")
local l = ns.db.writs[264017]
check(l.rep and l.rep.n == 1 and l.rep.sum == 175, "rep recorded after the turn-in")
check(ns.char.tierRep.J == 175 and ns.char.repBonus == 1, "175 for a Journeyman writ: no bonus")
check(l.zone == "Stranglethorn Vale" and l.npc == "Short John Mithril", "zone and customer learned")
check(ns.Reputation:GainedToday() == 175, "today's rep")
-- reputation arriving before the turn-in event
local other = ns.Writs:Get(264035)
M.questTitles[70002] = "Craftsman's Writ: Gnomish Universal Remote"
M.questID = 70002
M.FireEvent("QUEST_COMPLETE")
M.factions[FID].currentStanding = 4600
M.FireEvent("UPDATE_FACTION")
M.FireEvent("QUEST_TURNED_IN", 70002, 0, 0)
M.Advance(1)
check(ns.db.writs[264035].rep and ns.db.writs[264035].rep.sum == 175, "rep recorded when it arrives first")
check(#ns.char.pouchQueue == 2, "two pouches queued")
-- open a coin pouch
M.loot = { "Item-1-0-ABC" }
M.guidItems["Item-1-0-ABC"] = 284584
M.FireEvent("LOOT_OPENED")
M.money = M.money + 3500
M.FireEvent("LOOT_CLOSED")
M.Advance(1)
check(ns.db.coin.J and ns.db.coin.J.sum == 3500 and ns.db.coin.J.n == 1, "coin pouch money recorded for Journeyman")
local avg, observed = ns.Writs:GetCoin("J")
check(avg == 3500 and observed, "observed coin average used")
local sum = ns.Writs:Summary()
check(sum.done == 2 and sum.doneToday == 2 and sum.repToday == 350, "summary after turn-ins")
-- the daily reset: today's count starts again, the orders stay done
M.Advance(7 * 3600)
M.resetIn = 23 * 3600
check(ns.Writs:IsDone(other) and not ns.Writs:DoneToday(other), "a new day: still done (each order once), not counted today")
check(ns.Writs:Summary().doneToday == 0, "today's count starts again")

---------------------------------------------------------------------------
section("writs delivered before the addon saw them")
---------------------------------------------------------------------------
local hg, rlh, wrong = ns.Writs:Get(264040), ns.Writs:Get(264146), ns.Writs:Get(264041)
check(hg.questID == 94240 and hg.questVerified, "quest ID derived from the item ID and confirmed by title")
check(rlh.questID == 94346 and rlh.questVerified and M.questRequests >= 1, "uncached quest title requested, then confirmed")
check(wrong.questID == nil, "a derived quest ID whose title doesn't match is dropped")
check(ns.Writs:Get(264160).questID == 94360 and ns.Writs:Get(264011).questID == 94004, "every writ gets a quest ID (264011 is an exception)")
check(not ns.Writs:IsDone(hg), "not delivered yet")
M.completed[94240] = true -- handed in before the addon was installed
check(ns.Writs:IsDone(hg) and not ns.Writs:DoneToday(hg), "a writ done before install shows as done")
local s2 = ns.Writs:Summary()
check(s2.done == 3 and s2.doneToday == 0, "counted as done (" .. s2.done .. ")")
M.completed[94240] = nil

---------------------------------------------------------------------------
section("item IDs and zones found in game")
---------------------------------------------------------------------------
local function InLog(text)
  for _, line in ipairs(ns.db.log) do if line:find(text, 1, true) then return true end end
  return false
end
check(ns.Items:GetID("Elixir of Ogre's Strength") == 3391, "candidate ID confirmed by the item's name")
check(ns.Items:GetID("Pearl-Handled Dagger") == 5540, "candidate accepted when only the capitalisation differs")
check(ns.Items:GetID("Potion of Demonslaying") == 9224, "writ items are known by ID, whatever the client calls them")
check(ns.Items:GetID("Waylaid Crate: Artisan Ingots") == 248712, "crate ID found by reading Forever's item ID range")
check(InLog("item ID scan:"), "the ID search is logged")
check(ns.db.itemScan ~= nil, "the ID range is read once per client build")
M.questLog = { { questID = 94342, mapID = 1434 } } -- the Tranquil Mechanical Yeti writ (no known zone) is in the quest log
M.FireEvent("QUEST_ACCEPTED", 94342)
M.Advance(2)
check(ns.Writs:Get(264142).zone == "Stranglethorn Vale", "turn-in zone learned from the quest's map marker")
check(ns.db.writs[264142].zone == "Stranglethorn Vale", "and saved")
M.questLog = {}
local cvq = ns.UI.CrateView
local ingots, ore
for _, c in ipairs(ns.Data.Crates) do
  if c.short == "Artisan Ingots" then ingots = c end
  if c.kind == "gathered" and not ore then ore = c end
end
check(cvq.Quality(ingots) == 2, "crate quality from the item")
check(cvq.Quality(ore) == 1, "gathered-goods crate counts as white")
check(cvq.Name(ingots):find("1eff00", 1, true), "crate name in its quality colour")
check(cvq.NameSort(ingots) < cvq.NameSort(ore), "sorting puts green crates before white ones")

---------------------------------------------------------------------------
section("pricing")
---------------------------------------------------------------------------
ns.Pricing:Store(765, { { unit = 25, qty = 30 }, { unit = 20, qty = 10 } }, "test")
local cost, enough = ns.Pricing:Cost(765, 20)
check(cost == 10 * 20 + 10 * 25 and enough, "ladder cost for 20 Silverleaf")
local c2, e2 = ns.Pricing:Cost(765, 100)
check(c2 == 10 * 20 + 30 * 25 and e2 == false, "not enough listed flagged")
ns.Pricing:Store(2447, {}, "test")
local c3, e3, t3 = ns.Pricing:Cost(2447, 5)
check(c3 == nil and e3 == false and t3 ~= nil, "none listed")
check(ns.Pricing:Format(nil, t3):find("none listed"), "format none listed")
check(ns.U.Money(12345):find("GoldIcon", 1, true) and ns.U.Money(12345, true) == "1g 23s", "coin icons, plain text on request")
check(ns.CleanText(ns.U.Money(12345)) == "1g 23s", "the log turns coin icons back into g/s/c")
local P = ns.Pricing
local cc1, ce1, cp1 = P:CheapestCover({ { 125000, 32 }, { 3000, 1 } }, 1)
check(cc1 == 3000 and ce1 and #cp1 == 1 and cp1[1] == 2, "one unit: the cheapest single listing, not a cheaper-per-unit stack")
check(P:CheapestCover({ { 1000, 1 }, { 1200, 1 }, { 5000, 5 } }, 2) == 2200, "two singles beat a stack of five")
local cc4, ce4 = P:CheapestCover({ { 1000, 1 } }, 3)
check(cc4 == 1000 and ce4 == false, "not enough listed")
P:Store(264019, { { unit = 125000 / 32, qty = 32, buyout = 125000 }, { unit = 3000, qty = 1, buyout = 3000 } }, "test")
check(P:Cost(264019, 1) == 3000, "a writ costs its cheapest single listing (writs sell per auction)")
P:Store(264020, { { unit = 2000, qty = 32, single = true }, { unit = 3000, qty = 1, single = true } }, "test")
check(P:Cost(264020, 1) == 2000 and P:Cost(264020, 3) == 6000 and P:Get(264020).total == 33,
  "an item search row of 32 is 32 auctions of one, each at the row's price")

---------------------------------------------------------------------------
section("auction house: full scan, name learning, refresh, timeouts")
---------------------------------------------------------------------------
M.AddItem(91000, "Recipe: Lesser Troll's Blood Elixir")
M.AddItem(92000, "Testbrew Elixir", false) -- a made-up tracked item (real names come built in), name not cached: learned via item load
ns.Items:Track("Testbrew Elixir")
M.auctions = {
  { name = "Silverleaf", count = 20, buyout = 400, itemID = 765 },
  { name = "Silverleaf", count = 5, buyout = 75, itemID = 765 },
  { name = "Craftsman's Writ: Lesser Troll's Blood Elixir", count = 1, buyout = 12000, itemID = 264017 },
  { name = "Lesser Troll's Blood Elixir", count = 1, buyout = 2500, itemID = 3388 },
  { name = "Recipe: Lesser Troll's Blood Elixir", count = 1, buyout = 9000, itemID = 91000 },
  { name = nil, count = 1, buyout = 800, itemID = 92000, hasAll = false },
  { name = "Random Junk", count = 1, buyout = 5, itemID = 1 },
}
M.FireEvent("AUCTION_HOUSE_SHOW")
M.Advance(0.1)
local ok, why = ns.AH:StartFullScan()
check(ok, "full scan starts: " .. tostring(why))
M.Advance(2)
check(ns.Pricing:Get(765).min == 15, "unit price from replicate (75/5 = 15)")
check(ns.Items:GetID("Recipe: Lesser Troll's Blood Elixir") == 91000, "recipe ID learned from the scan")
check(ns.Pricing:Get(91000) ~= nil, "recipe priced")
check(ns.Items:GetID("Testbrew Elixir") == 92000, "item ID learned via item data load")
check(ns.Pricing:Get(92000) and ns.Pricing:Get(92000).min == 800, "priced after load")
check(ns.Items:GetID("Waylaid Crate: Expert Ore") == 248692, "crate IDs built in from the earlier scan")
check(ns.Pricing:Get(2770) and ns.Pricing:Get(2770).total == 0, "tracked item absent from scan = none listed")
check(ns.AH:FullScanCooldown() > 0, "15 minute cooldown active")
local ok2 = ns.AH:StartFullScan()
check(not ok2, "second full scan refused during cooldown")
-- writ cost
M.SetBag(0, {})
M.FireEvent("BAG_UPDATE_DELAYED")
M.Advance(1)
local wc = ns.Pricing:WritCost(stv)
check(wc.writPrice == 12000 and wc.itemMissing == 2500 and wc.recipePrice == 9000, "writ cost parts")
check(wc.total == 12000 + 2500 and wc.complete, "writ total: the writ and the item; the recipe isn't counted")
M.knownRecipes = { [91000] = true }
M.FireEvent("NEW_RECIPE_LEARNED") -- known recipes are re-read from tooltips after learning one
wc = ns.Pricing:WritCost(stv)
check(wc.recipeKnown and wc.total == 14500, "known recipe shown as known")
check(wc.repPerGold and math.abs(wc.repPerGold - 175 / 1.45) < 0.01, "rep per gold")

-- targeted refresh with a commodity, an item and one that never answers
M.searchResults[765] = { commodity = true, list = { { 18, 50 }, { 22, 100 } } }
M.searchResults[3388] = { commodity = false, list = { { 2100, 1 }, { 2600, 1 } } }
M.searchResults[2447] = false
ns.AH:SetPaused(false)
local added = ns.AH:QueueSearch({ 765, 3388, 2447, 765 })
check(added == 3, "duplicates ignored")
M.Advance(60)
check(ns.Pricing:Get(765).src == "search" and ns.Pricing:Get(765).min == 18, "commodity refreshed")
check(ns.Pricing:Get(3388).min == 2100, "item refreshed")
local tries = 0
for _, id in ipairs(M.sentSearches) do if id == 2447 then tries = tries + 1 end end
check(tries == 3, "no-answer item tried 1 + 2 retries (got " .. tries .. ")")
check(ns.AH:QueueLength() == 0, "queue drained")
-- random-suffix gear: searched by name, priced at the cheapest suffix
M.AddItem(8214, "Wild Leather Helmet")
M.items[8214].gear, M.items[8214].classID = true, 4
M.browse["Wild Leather Helmet"] = { { 8214, 1017, 9000, 2 }, { 8214, 1021, 7000, 1 } }
M.searchResults["8214:1021"] = { commodity = false, list = { { 7000, 1 }, { 7600, 1 } } }
ns.AH:QueueSearch({ 8214 })
M.Advance(10)
check(M.sentBrowses[#M.sentBrowses] == "Wild Leather Helmet", "suffix gear searched by name")
check(ns.Pricing:Get(8214) and ns.Pricing:Get(8214).min == 7000, "priced at its cheapest suffix")
check(ns.AH:GetAuctions(8214)[1].price == 7000 and ns.AH:GetAuctions(8214)[1].itemKey.itemSuffix == 1021, "that suffix's listings kept for buying")
check(ns.Pricing:Cost(8214, 1) == 7000, "costs the cheapest suffix")
-- gear that turns out to have suffixes: nothing under the plain item, so a name search
M.AddItem(3484, "Green Iron Boots")
M.items[3484].gear, M.items[3484].classID = true, 4
M.searchResults[3484] = { commodity = false, list = {} }
M.browse["Green Iron Boots"] = { { 3484, 77, 15000, 1 } }
M.searchResults["3484:77"] = { commodity = false, list = { { 15000, 1 } } }
ns.AH:QueueSearch({ 3484 })
M.Advance(10)
check(ns.db.suffixItems[3484] and ns.Pricing:Get(3484).min == 15000, "found under its suffix, and remembered")
M.AddItem(95001, "Silky Sash")
M.items[95001].classID = 4
M.AddItem(95003, "Testweave Sash") -- a made-up item: real names now come built in
M.items[95003].classID = 4
M.AddItem(95002, "Silky Gown of Stars")
check(not ns.Items:Offer("Silky Gown of Stars", 95002, "ah"), "not gear: a name with 'of' isn't a suffix")
ns.Items:Track("Testweave Sash")
check(ns.Items:Offer("Testweave Sash of the Owl", 95003, "ah") and ns.Items:GetID("Testweave Sash") == 95003 and ns.db.suffixItems[95003], "a suffixed name identifies the base item")
check(InLog("Refresh finished:"), "refresh summary logged")
-- Blizzard allows one full scan per 15 minutes for the whole account and ignores other calls.
-- Many AH addons spend it when the AH opens: HCraft reads their scan too.
M.Advance(16 * 60)
check(ns.AH:FullScanCooldown() == 0, "full scan wait over")
M.auctions[1].buyout = 200 -- 20 Silverleaf for 2s: 10c each now
C_AuctionHouse.ReplicateItems() -- another addon's full scan
M.Advance(2)
check(ns.Pricing:Get(765).min == 10 and ns.Pricing:Get(765).src == "full" and InLog("an auction list arrived that HCraft didn't ask for"),
  "another addon's full scan is read too")
check(ns.AH:FullScanCooldown() > 0, "and it starts the 15-minute wait")
-- the account's full scan went to another character or an addon before login: no answer
M.Advance(16 * 60)
M.replicateNextAt = M.serverTime + 10 * 60
do
  local scanFailed = 0
  ns:Subscribe("AH_FULL_SCAN_FAILED", function() scanFailed = scanFailed + 1 end)
  local function Explained()
    local n = 0
    for _, line in ipairs(M.printed) do if line:find("hasn't sent the auction list", 1, true) then n = n + 1 end end
    return n
  end
  check(ns.AH:StartFullScan() and ns.AH:GetStatus():find("waiting for the auction house", 1, true), "full scan asked for")
  M.Advance(31)
  check(scanFailed == 1 and ns.AH:GetStatus():find("No full scan from Blizzard yet", 1, true) and Explained() == 1,
    "no answer in 30 seconds: it says why in chat, and the tabs search the rows on screen instead")
  local wait = ns.AH:FullScanCooldown()
  check(wait > 0 and wait <= 90 and not ns.AH:StartFullScan(), "it asks again after 2 minutes, not 15: the limit may free up any time")
  M.Advance(90)
  check(ns.AH:StartFullScan(), "asks again")
  M.Advance(31)
  check(scanFailed == 2 and Explained() == 1, "the chat line comes once a session")
  M.auctions[1].buyout = 100
  ns.Pricing:Store(3388, { { unit = 2100, qty = 1, single = true } }, "search", M.serverTime + 5) -- searched after the list was made
  M.FireEvent("REPLICATE_ITEM_LIST_UPDATE") -- the list turns up late after all
  M.Advance(2)
  check(ns.Pricing:Get(765).min == 5 and ns.AH:FullScanCooldown() > 14 * 60, "a list that turns up late is still read, and the 15-minute wait counts from it")
  check(ns.Pricing:Get(3388).src == "search" and ns.Pricing:Get(3388).min == 2100, "it doesn't replace a newer search")
end
-- the AH closed before the list came: the next full scan reads that list instead of asking again
M.Advance(16 * 60)
M.replicateNextAt = 0
do
  local asked = M.replicateRequests
  check(ns.AH:StartFullScan(), "full scan asked for, then the AH closes")
  M.FireEvent("AUCTION_HOUSE_CLOSED")
  M.auctions[1].buyout = 60
  M.Advance(2)
  check(ns.Pricing:Get(765).min == 5, "a list that comes with the AH closed isn't read then")
  M.FireEvent("AUCTION_HOUSE_SHOW")
  M.Advance(120)
  check(ns.AH:StartFullScan() and M.replicateRequests == asked + 1, "the next full scan uses it without asking Blizzard again")
  M.Advance(0.1)
  check(ns.Pricing:Get(765).min == 3 and InLog("reading the auction list loaded"), "and reads it")
  local empty = M.auctions
  M.auctions = {}
  M.FireEvent("REPLICATE_ITEM_LIST_UPDATE")
  M.Advance(0.1)
  check(ns.Pricing:Get(765).min == 3 and InLog("an empty auction list arrived"), "an empty list never wipes the prices")
  M.auctions = empty
end
-- searches wait while the AH's search system is busy, and go on even if its ready event never comes
M.throttleBusy = true
M.searchResults[2589] = { commodity = true, list = { { 9, 40 } } }
ns.AH:QueueSearch({ 2589 })
M.Advance(3)
check(ns.AH:QueueLength() == 1 and not (ns.Pricing:Get(2589) and ns.Pricing:Get(2589).src == "search"), "searches wait while the AH is busy")
M.throttleBusy = false
M.Advance(3)
check(ns.Pricing:Get(2589) and ns.Pricing:Get(2589).min == 9 and ns.AH:QueueLength() == 0, "and go on once it's ready, without the ready event")
-- closing the AH stops everything
ns.AH:QueueSearch({ 2770, 2771 })
M.FireEvent("AUCTION_HOUSE_CLOSED")
check(ns.AH:QueueLength() == 0, "queue cleared on close")

---------------------------------------------------------------------------
section("vendor scan")
---------------------------------------------------------------------------
M.npc = FACTION.vendors.Alchemy
M.merchant = {
  { name = "Recipe: Mender's Potion", itemID = 250990, cost = 45, spellID = 4001, tooltip = { "Requires " .. FACTION.name .. " - Friendly", "Requires Alchemy (130)" } },
  { name = "Recipe: Elixir of Test Brightness", itemID = 93001, cost = 240, tooltip = { "Requires " .. FACTION.name .. " - Honored", "Already known" } },
}
M.AddItem(250989, "Mender's Potion")
M.schematics[4001] = { name = "Mender's Potion", outputItemID = 250989, quantityMin = 2, reagents = { { 2447, 3 } } }
M.FireEvent("MERCHANT_SHOW")
M.Advance(1)
local recipes, scan = ns.Vendor:GetRecipes("Alchemy")
check(scan and #recipes == 2, "vendor list replaces the guide list")
check(recipes[1].rep == "Friendly" and recipes[1].cost == 45 and recipes[1].skill == 130, "vendor gate, cost, skill parsed")
check(recipes[2].known, "known recipe from tooltip")
check(ns.Items:GetID("Recipe: Elixir of Test Brightness") == 93001, "recipe item ID learned at the vendor")
local guide = ns.Vendor:GetRecipes("Tailoring")
check(#guide == 67 and guide[1].source == "builtin" and guide[1].itemID, "tailoring from the built-in vendor scan (" .. #guide .. ")")
local mp = ns.RecipeInfo:Get("Alchemy", "Mender's Potion")
check(mp and mp.src == "schematic" and mp.created == 250989 and mp.count == 2 and mp.reagents[1].id == 2447 and mp.reagents[1].n == 3,
  "the vendor item's spell gives the recipe's schematic (made item, reagents)")
local bsList = ns.Vendor:GetRecipes("Blacksmithing")
local sentinel
for _, r in ipairs(bsList) do if r.name == "Sentinel's Wristguard" then sentinel = r end end
check(sentinel and sentinel.repSource == "guide", "the guide's gate found despite a spelling difference (Wristguard/Wristguards)")
for _, r in ipairs(bsList) do check(r.fullName:find("^Plans: "), "only recipes listed (no hammers or certifications): " .. r.fullName) end

---------------------------------------------------------------------------
section("recipe details: what recipes make, reagents")
---------------------------------------------------------------------------
local RI = ns.RecipeInfo
local function TL(list)
  local out = {}
  for i, t in ipairs(list) do out[i] = type(t) == "table" and t or { leftText = t } end
  return out
end
local rl = RI.ParseReagentList("Linen Cloth (2), Coarse Thread")
check(#rl == 2 and rl[1].name == "Linen Cloth" and rl[1].n == 2 and rl[2].n == 1, "reagent list parsed")
local rl2 = RI.ParseReagentList("2x Silk Cloth, Mageweave Cloth x3")
check(rl2[1].name == "Silk Cloth" and rl2[1].n == 2 and rl2[2].name == "Mageweave Cloth" and rl2[2].n == 3, "other count formats")
local pt = RI.ParseTooltip(TL({ "Recipe: Elixir of Lesser Spirit", "Requires Alchemy (65)", "Requires " .. FACTION.name .. " - Friendly",
  "Use: Teaches you how to make Elixir of Lesser Spirit.", "", "Elixir of Lesser Spirit", "Requires Level 25",
  "Use: Increases Spirit by 8 for 1 hour.", "", "Requires Peacebloom (2), Leaded Vial", "Sell Price: 10" }), "Elixir of Lesser Spirit")
check(pt.skill == 65 and pt.rep == "Friendly", "recipe tooltip: skill and reputation")
check(pt.createdName == "Elixir of Lesser Spirit", "recipe tooltip: the made item's name")
check(pt.reagents and #pt.reagents == 2 and pt.reagents[1].name == "Peacebloom" and pt.reagents[1].n == 2 and pt.reagents[2].name == "Leaded Vial",
  "recipe tooltip: the reagents line after the made item")
local ench = RI.ParseTooltip(TL({ "Formula: Enchant Bracer - Lesser Strength", "Requires Enchanting (140)",
  "Use: Teaches you how to permanently enchant a bracer.", "", "Requires Soul Dust (2), Strange Dust" }), "Enchant Bracer - Lesser Strength")
check(ench.createdName == nil and ench.reagents and #ench.reagents == 2 and ench.reagents[1].n == 2, "enchant formula: reagents, no item")
check(RI.ParseTooltip(TL({ "Requires " .. FACTION.name .. " (Honored)" }), nil).rep == "Honored", "reputation in another wording")
-- read by item ID, no vendor needed: a Tailoring recipe from the built-in list
local sbID
for _, r in ipairs(ns.Vendor:GetRecipes("Tailoring")) do if r.name == "Silky Boots" then sbID = r.itemID end end
check(sbID == 253892, "recipe item ID from the built-in list")
M.AddItem(253891, "Silky Boots")
M.items[253891].equipLoc, M.items[253891].classID = "INVTYPE_FEET", 4
M.AddItem(2320, "Coarse Thread")
M.AddItem(sbID, "Pattern: Silky Boots")
M.items[sbID].tooltip = { "Pattern: Silky Boots", "Requires Tailoring (60)", "Use: Teaches you how to sew Silky Boots.", "",
  "Silky Boots", { leftText = "Feet", rightText = "Cloth", type = 21 }, "Requires Level 12", "", "Requires Bolt of Linen Cloth (3), Coarse Thread (2)" }
ns.Data.RecipeDetails["Tailoring:Silky Boots"] = nil -- read from the made-up tooltip above, not the built-in data
RI:ScanRecipeItems()
M.Advance(30)
local sb = RI:Get("Tailoring", "Silky Boots")
check(sb and sb.src == "tooltip" and #sb.reagents == 2 and sb.reagents[1].n == 3, "reagents read from the recipe's tooltip by item ID")
local sbr = RI:Reagents("Tailoring", "Silky Boots")
check(sbr[1].id == 2996 and sbr[2].id == 2320, "reagent item IDs (built in / from the client)")
check(RI:Created("Tailoring", "Silky Boots") == 253891, "made item found by its name")
local slotKey, slotLabel = RI:Slot("Tailoring", "Silky Boots")
check(slotKey == "INVTYPE_FEET" and slotLabel == "Feet", "the made item's slot")
-- the built-in data (from a profession window: exact IDs) beats reagent names read off a tooltip,
-- which only match on an English client; your own profession window beats both
ns.Data.RecipeDetails["Tailoring:Testweave Robe"] = { src = "schematic", created = 95010, reagents = { { id = 2996, name = "Bolt of Linen Cloth", n = 4 } } }
ns.db.recipeInfo["Tailoring:Testweave Robe"] = { src = "tooltip", reagents = { { name = "Leinenstoffballen", n = 4 } } }
check(RI:Get("Tailoring", "Testweave Robe").src == "schematic", "built-in profession-window data beats a tooltip")
ns.db.recipeInfo["Tailoring:Testweave Robe"] = { src = "tradeskill", reagents = { { id = 2996, name = "Bolt of Linen Cloth", n = 5 } } }
check(RI:Get("Tailoring", "Testweave Robe").src == "tradeskill", "your own profession window beats the built-in data")
-- the December 8, 2026 hotfixes made many reputation recipes cheaper to craft: a reading taken since
-- then beats older data from a better source, if every reagent has an item ID
local CHANGED = ns.Data.RECIPES_CHANGED_AT
ns.db.recipeInfo["Tailoring:Testweave Robe"] = { src = "tooltip", t = CHANGED + 60, reagents = { { id = 2996, name = "Bolt of Linen Cloth", n = 2 } } }
check(RI:Get("Tailoring", "Testweave Robe").reagents[1].n == 2, "a reading since the recipe changes beats the older built-in data")
ns.db.recipeInfo["Tailoring:Testweave Robe"].reagents = { { name = "Leinenstoffballen", n = 2 } }
check(RI:Get("Tailoring", "Testweave Robe").src == "schematic", "but not with reagent names only")
ns.db.recipeInfo["Tailoring:Testweave Robe"] = { src = "tradeskill", t = CHANGED - 60, reagents = { { id = 2996, name = "Bolt of Linen Cloth", n = 4 } } }
RI:Record("Tailoring", "Testweave Robe", { reagents = { { id = 2996, n = 2 } } }, "tooltip")
check(ns.db.recipeInfo["Tailoring:Testweave Robe"].src == "tooltip" and RI:Get("Tailoring", "Testweave Robe").reagents[1].n == 2,
  "a profession-window reading from before the change gives way to a fresh tooltip")
RI:Record("Tailoring", "Testweave Robe", { reagents = { { id = 2996, n = 3 } } }, "tradeskill")
RI:Record("Tailoring", "Testweave Robe", { reagents = { { id = 2996, n = 9 } } }, "tooltip")
check(RI:Get("Tailoring", "Testweave Robe").reagents[1].n == 3, "a fresh profession-window reading still beats a later tooltip")
-- built-in reagents from Wowhead, read after the change (tools/bake_wowhead_recipes.py)
ns.Data.RecipeDetails["Tailoring:Testweave Robe"] = { src = "wowhead", t = CHANGED + 86400, created = 95010, reagents = { { id = 2996, name = "Bolt of Linen Cloth", n = 1 } } }
ns.db.recipeInfo["Tailoring:Testweave Robe"] = { src = "tradeskill", t = CHANGED - 60, reagents = { { id = 2996, name = "Bolt of Linen Cloth", n = 4 } } }
check(RI:Get("Tailoring", "Testweave Robe").reagents[1].n == 1, "fresh built-in data beats your profession window from before the change")
ns.db.recipeInfo["Tailoring:Testweave Robe"] = { src = "schematic", t = CHANGED + 2 * 86400, reagents = { { id = 2996, name = "Bolt of Linen Cloth", n = 2 } } }
check(RI:Get("Tailoring", "Testweave Robe").reagents[1].n == 2, "a reading in game since then beats Wowhead's")
local wtip = ns.Data.RecipeDetails["Engineering:Stealthman 52"]
check(wtip and wtip.src == "wowhead" and wtip.t >= CHANGED and #wtip.reagents == 3, "the built-in data has Wowhead's reagents for the changed recipes")
ns.Data.RecipeDetails["Tailoring:Testweave Robe"], ns.db.recipeInfo["Tailoring:Testweave Robe"] = nil, nil
check(InLog("recipe tooltips:"), "recipe tooltip reading logged")
-- the profession window: exact IDs for every Merchant's Favor recipe it lists
M.AddItem(253893, "Silky Gloves")
M.tradeProfession = "Tailoring"
M.tradeRecipes = { [3001] = { name = "Silky Gloves", learned = true }, [3002] = { name = "Linen Bag", learned = true } }
M.schematics[3001] = { name = "Silky Gloves", outputItemID = 253893, quantityMin = 1, reagents = { { 2996, 2 }, { 2320, 1 } } }
M.FireEvent("TRADE_SKILL_SHOW")
M.Advance(2)
local sg = RI:Get("Tailoring", "Silky Gloves")
check(sg and sg.src == "tradeskill" and sg.created == 253893 and sg.reagents[1].id == 2996 and sg.reagents[1].n == 2, "profession window: made item and reagents by ID")
local sgKnown
for _, r in ipairs(ns.Vendor:GetRecipes("Tailoring")) do if r.name == "Silky Gloves" then sgKnown = r.known end end
check(sgKnown, "a learned recipe is marked known from the profession window")
check(InLog("profession window Tailoring"), "profession window logged")
local tracked = ns.AH:TrackedIDs()
check(tracked[253892] and tracked[253891] and tracked[2320], "recipes, what they make and reagents are priced by the full scan")
-- what a recipe makes when nothing has said yet: first the ID step seen in the pairs we know
-- (Silky Boots: recipe 253892, item 253891), then the IDs right around the recipes still missing one.
-- Every real recipe knows what it makes now (built in), so this runs on a made-up Cooking list.
local builtinMissing, builtinTotal = {}, 0
for _, prof in ipairs(ns.Data.PROFESSIONS) do
  for _, r in ipairs(ns.Vendor:GetRecipes(prof)) do
    local made, _, enchant = RI:Created(prof, r.name)
    if r.source == "builtin" and not enchant then
      builtinTotal = builtinTotal + 1
      if not made then builtinMissing[#builtinMissing + 1] = prof .. ":" .. r.name end
    end
  end
end
check(builtinTotal > 100 and #builtinMissing == 0, "every built-in recipe knows what it makes (" .. builtinTotal
  .. " checked; missing: " .. table.concat(builtinMissing, ", ") .. ")")
local realCooking = ns.db.vendors[SIDE] and ns.db.vendors[SIDE].Cooking
ns.db.vendors[SIDE] = ns.db.vendors[SIDE] or {}
local testDishes = {}
for i = 1, 6 do
  local id = 96000 + i * 40
  M.AddItem(id, "Recipe: Testdish " .. i)
  testDishes[i] = { name = "Testdish " .. i, fullName = "Recipe: Testdish " .. i, itemID = id, cost = 45 }
end
ns.db.vendors[SIDE].Cooking = { t = 1, items = testDishes }
local byProf, allSteps = RI:Steps()
local step = allSteps[1]
check(step and step ~= 0, "an ID step seen in the pairs we know (" .. tostring(step) .. ")")
local pat, near, nearOff
local candidates = {}
for _, prof in ipairs(ns.Data.PROFESSIONS) do
  for _, r in ipairs(ns.Vendor:GetRecipes(prof)) do
    local made, _, enchant = RI:Created(prof, r.name)
    if r.itemID and not made and not enchant then candidates[#candidates + 1] = { prof = prof, name = r.name, itemID = r.itemID } end
  end
end
for _, e in ipairs(candidates) do
  if not pat and not M.items[e.itemID + step] then pat = e end
end
check(pat, "recipes that don't know what they make yet")
M.AddItem(pat.itemID + step, pat.name, false) -- the usual step
-- one off the pattern: an ID near its recipe that the pattern won't try for any recipe
-- (recipe IDs are dense, so another recipe's step can land on it)
local tried = {}
for _, m in ipairs((RI:MissingCreated())) do
  for _, d in ipairs(byProf[m.prof] or {}) do tried[m.recipeID + d] = true end
  for _, d in ipairs(allSteps) do tried[m.recipeID + d] = true end
end
for _, e in ipairs(candidates) do
  if not near and e ~= pat then
    for off = -8, 8 do
      local id = e.itemID + off
      if not near and off ~= 0 and off ~= step and not tried[id] and not M.items[id] then near, nearOff = e, off end
    end
  end
end
check(near, "a recipe with an ID nearby that the pattern doesn't try")
M.AddItem(near.itemID + nearOff, near.name, false) -- off the pattern
RI:GuessByPattern()
M.Advance(120)
check(RI:Created(pat.prof, pat.name) == pat.itemID + step, "made item found by the ID step of the known pairs")
check(not RI:Created(near.prof, near.name), "the pattern alone misses one off the pattern")
local _, knownBefore, totalMade = RI:MissingCreated()
check(RI:Identify(), "identify starts")
check(not RI:Identify(), "one at a time")
M.Advance(400)
check(RI:Created(near.prof, near.name) == near.itemID + nearOff, "the IDs around the recipe find the rest")
local _, knownAfter = RI:MissingCreated()
check(not RI.identifying and knownAfter == knownBefore + 1 and InLog("identify:"), "identify finishes and logs what it found")
check(totalMade > knownAfter and knownAfter >= 4, "recipes that make an item are counted (" .. knownAfter .. " of " .. totalMade .. ")")
ns.db.vendors[SIDE].Cooking = realCooking
local spt = RI.ParseTooltip({ { leftText = "Use: Teaches you how to sew Silky Cape.", type = 38, spellID = 777 } }, "Silky Cape")
check(spt.spellIDs and spt.spellIDs[1] == 777, "a spell ID on a tooltip line is kept")
check(RI.DescribeLines({ { leftText = "x", type = 38, spellID = 777 } }):find("spellID=777", 1, true), "the log shows a tooltip line's other fields")
-- Forever's recipe tooltips (lines as the game sent them, 2026-11-27): the made item comes as a
-- nested block before "Use:", showing "Retrieving item information" (an error line) while it
-- loads; the reagents follow "Use:" as a plain line; then "Requires Alchemy (75)".
local L = function(t, text) return { type = t, leftText = text } end
local mageblood = { L(22, "Recipe: Lesser Mageblood Elixir"), L(20, "Binds when picked up"), L(19, ""), L(41, "Retrieving item information"),
  L(38, "Use: Teaches you how to craft Lesser Mageblood Elixir."), L(0, "Kingsblood (3), Empty Vial"), L(43, "Requires Alchemy (75)"), L(11, "") }
local fp = RI.ParseTooltip(mageblood, "Lesser Mageblood Elixir")
check(fp.incomplete, "Forever tooltip: the loading made item marks it to be read again")
check(fp.reagents and #fp.reagents == 2 and fp.reagents[1].name == "Kingsblood" and fp.reagents[1].n == 3 and fp.reagents[2].name == "Empty Vial",
  "Forever tooltip: the reagents after Use: (no Requires before them)")
check(fp.createdName == "Lesser Mageblood Elixir" and fp.createdFromLearn and fp.skill == 75, "Forever tooltip: the made item from the Use: line, the skill after it")
local arcane = { L(22, "Recipe: Lesser Arcane Elixir"), L(20, "Binds when picked up"), L(19, ""), L(41, "Retrieving item information"),
  L(38, "Use: Teaches you how to craft Lesser Arcane Elixir."), L(43, "Requires Alchemy (120)"), L(11, "") }
local ap = RI.ParseTooltip(arcane, "Lesser Arcane Elixir")
check(ap.incomplete and not ap.reagents and ap.skill == 120, "Forever tooltip still loading its reagents: read again later")
local loaded = { L(22, "Recipe: Lesser Mageblood Elixir"), L(20, "Binds when picked up"), L(19, ""), L(22, "Lesser Mageblood Elixir"),
  L(0, "Use: Restores 600 mana over 30 sec."), L(0, "Requires Level 25"), L(38, "Use: Teaches you how to craft Lesser Mageblood Elixir."),
  L(0, "Kingsblood (3), Empty Vial"), L(43, "Requires Alchemy (75)"), L(11, "") }
local lp = RI.ParseTooltip(loaded, "Lesser Mageblood Elixir")
check(not lp.incomplete and lp.reagents and #lp.reagents == 2 and lp.createdName == "Lesser Mageblood Elixir",
  "Forever tooltip, loaded: the made item's own Use: line doesn't count as the recipe's")
check(RI.TaughtName("Use: Teaches you how to make a Thorium Grenade.") == "Thorium Grenade", "the taught name drops a/an")
-- reading it: the first read is still loading, the retry gets the reagents
local mbID = 250960
M.AddItem(mbID, "Recipe: Lesser Mageblood Elixir")
M.items[mbID].tooltip = mageblood
local mbArcane = 250961
M.AddItem(mbArcane, "Recipe: Lesser Arcane Elixir")
M.items[mbArcane].tooltip = arcane
local firstGot
RI:ReadRecipeItem("Alchemy", "Lesser Arcane Elixir", mbArcane, function(got) firstGot = got end)
M.Advance(1)
check(firstGot == "retry", "a recipe still loading is read again")
M.items[mbArcane].tooltip = { L(22, "Recipe: Lesser Arcane Elixir"), L(20, "Binds when picked up"), L(19, ""), L(22, "Lesser Arcane Elixir"),
  L(38, "Use: Teaches you how to craft Lesser Arcane Elixir."), L(0, "Goldthorn (3), Dragon's Teeth, Leaded Vial"), L(43, "Requires Alchemy (120)") }
local secondGot
RI:ReadRecipeItem("Alchemy", "Lesser Arcane Elixir", mbArcane, function(got) secondGot = got end)
M.Advance(1)
local arcInfo = ns.db.recipeInfo[RI.Key("Alchemy", "Lesser Arcane Elixir")] -- what the tooltip gave (the built-in data still wins in RI:Get)
check(secondGot == true and arcInfo and arcInfo.reagents and #arcInfo.reagents == 3 and arcInfo.createdName == "Lesser Arcane Elixir",
  "the second read keeps the reagents and the made item's name")

---------------------------------------------------------------------------
section("UI smoke test")
---------------------------------------------------------------------------
local function Drawn(t)
  local n = 0
  for _, rf in ipairs(t.rowFrames) do if rf:IsShown() and rf.row then n = n + 1 end end
  return n
end
ns.UI.MainWindow:Toggle()
check(ns.UI.MainWindow:IsShown(), "main window opens")
local writsTable = ns.UI.Tabs[1].table
check(not writsTable.empty:IsShown(), "no 'nothing matches' text before the table is laid out")
M.Advance(0) -- the client lays the new window out on the next frame
check(writsTable.colX ~= nil, "writs table laid out after the first frame")
check(Drawn(writsTable) > 10 and not writsTable.empty:IsShown(), "writs table draws rows (" .. Drawn(writsTable) .. ")")
check(writsTable.flat[1].isHeader and writsTable.flat[1].title:find("to do: +", 1, true), "group header shows the reputation and cost total")
local statusCell = writsTable.rowFrames[2].cells.status
local _, _, _, statusX = statusCell:GetPoint(1)
check(statusCell:GetWidth() >= 16 and statusX >= writsTable.gutter, "the status column keeps room for its icon, beside the row icon (" .. statusCell:GetWidth() .. "px)")
-- hovering the crafted item's cell shows that item's plain tooltip; the order name shows ours
local wt1 = ns.UI.Tabs[1]
wt1.state.search = "Troll's Blood"
wt1:Refresh()
M.Advance(0)
local hrf = writsTable.rowFrames[2]
check(hrf.row and hrf.row.items and hrf.row.items.have == 3388, "the item cell knows its item")
local function CursorOn(rf, key)
  for i, col in ipairs(writsTable.columns) do
    if col.key == key then M.cursorX = rf:GetLeft() + writsTable.colX[i].x + writsTable.colX[i].w / 2 end
  end
end
CursorOn(hrf, "have")
M.Script(hrf, "OnEnter")
local plain = table.concat(GameTooltip.lines, "\n")
check(GameTooltip.lines[1] == "Lesser Troll's Blood Elixir" and not plain:find(ns.title, 1, true) and not plain:find("Rewards", 1, true), "item cell: plain item tooltip")
CursorOn(hrf, "name")
M.Advance(0.2)
check(table.concat(GameTooltip.lines, "\n"):find("Rewards", 1, true), "moving to the order name shows our tooltip")
M.Script(hrf, "OnLeave")
wt1.state.search = nil
wt1:Refresh()
for _, tab in ipairs(ns.UI.Tabs) do
  ns.UI.MainWindow:Select(tab.id)
  M.Advance(0)
  ns.UI.MainWindow:Refresh()
  check(tab.frame ~= nil, "tab built: " .. tab.id)
  check(Drawn(tab.table) > 0, "rows drawn: " .. tab.id)
  -- exercise sorting on every column and the first row's tooltip
  for _, col in ipairs(tab.table.columns) do
    tab.table.sortKey = col.key
    tab.table:Rebuild()
  end
  for _, rf in ipairs(tab.table.rowFrames) do
    if rf.row and not rf.row.isHeader and rf.row.onEnter then
      M.Script(rf, "OnEnter")
      if tab.id == "writs" then
        local own, rewards = 0, 0
        for _, line in ipairs(GameTooltip.lines) do
          if line:find(ns.title, 1, true) then own = own + 1 end
          if line:find("Rewards", 1, true) then rewards = rewards + 1 end
        end
        check(own == 0 and rewards == 1, "row tooltip shows the details once (no second copy from the item hook)")
      end
      break
    end
  end
  -- collapse a group
  for _, rf in ipairs(tab.table.rowFrames) do
    if rf.row and rf.row.isHeader then M.Click(rf); break end
  end
end
check(ns.UI.Tabs[2].table.flat[1].title:find(ns.U.FavorIcon(), 1, true), "crate group header shows the Favor (with its icon) and cost total")
local writsTab = ns.UI.Tabs[1]
writsTab.state.group = "rep"; writsTab.state.rep = "E"; writsTab:Refresh()
writsTab.state.group = "prof"; writsTab.state.rep = nil; writsTab.state.zone = "continent:Kalimdor"; writsTab:Refresh()
writsTab.state.group = "none"; writsTab:Refresh()
writsTab.state.group = "zone"; writsTab.state.zone = nil; writsTab:Refresh()

-- writs this character has done are greyed out (each order once)
ns.UI.MainWindow:Select("writs")
local stvWrit = ns.Writs:Get(264017)
M.completed[stvWrit.questID] = true
writsTab.state.search = "Troll's Blood"
writsTab:Refresh()
M.Advance(0)
local drow, drf
for _, rf in ipairs(writsTab.table.rowFrames) do
  if rf.row and rf.row.writ == stvWrit then drow, drf = rf.row, rf end
end
check(drow and drow.dim, "done: the row is greyed out")
check(not drf.cells.name:GetText():find("|c", 1, true) and drf.cells.name:GetTextColor() < 0.6, "greyed: colour codes gone, grey text")
M.completed[stvWrit.questID] = nil
writsTab.state.search = nil
writsTab:Refresh()

-- money columns: gold, silver and copper in fixed slots, so the units line up
local mt = ns.UI.W.Table(UIParent, { { key = "name", title = "Name", width = 100 }, { key = "price", title = "Price", width = 120, money = true } }, { name = "money test" })
mt:SetSize(300, 200)
mt:SetPoint("TOPLEFT")
mt:SetGroups({ { key = "g", rows = {
  { cells = { name = "a" }, money = { price = 12345 } },
  { cells = { name = "b" }, money = { price = { 2050, color = "9d9d9d", mark = "*" } } },
  { cells = { name = "c", price = "none listed" } } } } })
M.Advance(0)
local m1, m2, r3 = mt.rowFrames[1].money.price, mt.rowFrames[2].money.price, mt.rowFrames[3]
check(m1.g:GetText():find("^1|T") and m1.s:GetText():find("^23|T") and m1.c:GetText():find("^45|T"), "1g 23s 45c: every unit in its slot, as Blizzard's AH shows prices")
check(m2.g:GetText() == "" and m2.s:GetText():find("^20|T") and m2.c:GetText():find("^50|T") and m2.mark:GetText() == "*", "20s 50c: no gold, silver and copper in their slots")
mt:SetGroups({ { key = "g", rows = { { cells = { name = "d" }, money = { price = 30000 } } } } })
check(mt.rowFrames[1].money.price.s:GetText():find("^0|T") and mt.rowFrames[1].money.price.c:GetText():find("^0|T"), "zero silver and copper are shown (3g 0s 0c), so every row has the same shape")
local function Anchor(f) local _, rel, _, x = f:GetPoint(1); return rel, x end
local ar1, ax1 = Anchor(m1.mark)
local ar2, ax2 = Anchor(m2.mark)
check(ar1 == mt.rowFrames[1] and ar2 == mt.rowFrames[2] and ax1 == ax2 and m1.c:GetWidth() == m2.c:GetWidth() and m1.c:GetWidth() > 0
  and m1.s:GetWidth() == m2.s:GetWidth() and select(2, m1.c:GetPoint(1)) == m1.mark and select(2, m1.s:GetPoint(1)) == m1.c,
  "silver and copper sit in the same slots on every row")
check(r3.cells.price:GetText() == "none listed" and not r3.money.price.g:IsShown(), "text where there's no price")
mt:Hide()

-- recipes: what each makes (hover for the item), its reagents under it, three ways to group
local rt
for _, tab in ipairs(ns.UI.Tabs) do if tab.id == "recipes" then rt = tab end end
ns.UI.MainWindow:Select("recipes")
rt.state.prof, rt.state.group, rt.state.search = "Tailoring", "rep", "Silky Boots"
rt:Refresh()
M.Advance(0)
local rrow
for _, r in ipairs(rt.table.flat) do if r.recipe and r.recipe.name == "Silky Boots" then rrow = r end end
check(rrow and rrow.cells.creates:find("Silky Boots", 1, true) and rrow.items.creates == 253891, "Creates column: the made item")
check(rrow.item == 253892, "the rest of the row shows the recipe's own tooltip")
check(rrow.cells.mats == "" and not (rrow.money and rrow.money.mats), "AH prices only inside the accordion, not on the recipe row")
check(rrow.children and #rrow.children == 5 and rrow.children[1].item == 2996 and rrow.children[2].item == 2320, "the recipe opens to its reagents, each one hoverable")
check(rrow.children[1].cells.creates:find("need", 1, true) and rrow.children[1].cells.creates:find("have", 1, true), "reagent rows: need and have")
check(rrow.children[3].cells.name:find("Mats for one craft", 1, true) and rrow.children[4].item == 253892
  and rrow.children[5].cells.name:find("Sold by", 1, true), "then the mats total, the recipe on the AH and its vendor")
check(rrow.cells.cost:find(ns.U.FavorIcon(), 1, true), "Favor cost with the Favor icon")
-- the made item's own required level first, the guide's only when the game has none
table.insert(ns.Data.Recipes, { prof = "Tailoring", name = "Silky Boots", level = 12, skill = 60, cost = 30, rep = "Neutral" })
M.items[253891].minLevel = 20
rt:Refresh()
M.Advance(0)
for _, r in ipairs(rt.table.flat) do if r.recipe and r.recipe.name == "Silky Boots" then rrow = r end end
check(rrow.cells.level == "20", "required level: the made item's own (20), not the guide's (12): " .. tostring(rrow.cells.level))
M.items[253891].minLevel = nil
table.remove(ns.Data.Recipes)
rt:Refresh()
M.Advance(0)
for _, r in ipairs(rt.table.flat) do if r.recipe and r.recipe.name == "Silky Boots" then rrow = r end end
local before = #rt.table.flat
local rrf
for _, rf in ipairs(rt.table.rowFrames) do
  if rf.row == rrow then rrf = rf end
end
local function RecipeCursor(key)
  for i, col in ipairs(rt.table.columns) do
    if col.key == key then M.cursorX = rrf:GetLeft() + rt.table.colX[i].x + rt.table.colX[i].w / 2 end
  end
end
RecipeCursor("name")
M.Script(rrf, "OnEnter")
check(GameTooltip.lines[1] == "Pattern: Silky Boots", "hovering the recipe shows the recipe (" .. tostring(GameTooltip.lines[1]) .. ")")
RecipeCursor("creates")
M.Advance(0.2)
check(GameTooltip.lines[1] == "Silky Boots", "hovering Creates shows the made item")
M.Script(rrf, "OnLeave")
M.Click(rrf)
check(#rt.table.flat == before + 5 and rt.table.flat[3].isChild, "a click opens the recipe like an accordion")
M.Click(rrf)
check(#rt.table.flat == before, "and closes it again")
rt.state.prof, rt.state.search = "Alchemy", "Elixir of Test Brightness" -- made up, so nothing is known about it
rt:Refresh()
local unknown
for _, r in ipairs(rt.table.flat) do if r.recipe and r.recipe.name == "Elixir of Test Brightness" then unknown = r end end
check(unknown and unknown.children and #unknown.children >= 2 and unknown.children[1].cells.name:find("not known yet", 1, true), "a recipe without known reagents opens too")
rt.state.prof = "Tailoring"
rt.state.group, rt.state.search = "skill", "Silky Boots"
rt:Refresh()
check(rt.table.flat[1].isHeader and rt.table.flat[1].title:find("Apprentice (1-75)", 1, true), "grouped by skill bracket")
rt.state.group, rt.state.prof = "slot", nil
rt:Refresh()
check(rt.table.flat[1].isHeader and rt.table.flat[1].title:find("Feet", 1, true), "grouped by the made item's slot")
rt.state.group, rt.state.search = "rep", nil
rt:Refresh()
check(rt.identify and rt.identify:GetText() == "Find made items", "the Recipes tab has a Find made items button")
M.Click(rt.identify)
check(rt.identify:GetText() == "Looking..." and not rt.identify:IsEnabled(), "the button shows it's looking")
M.Advance(400)
check(rt.identify:GetText() == "Find made items" and rt.identify:IsEnabled(), "and is ready again when it's done")
check(rt.summary:GetText():find("know what they make", 1, true), "the summary counts the recipes that know what they make")

-- minimap tooltip and addon compartment
local mmb = _G.HCraftMinimapButton
check(mmb and mmb.letter and mmb.letter:GetText() == "H" and mmb.icon, "minimap button: a crate with an H on it")
check(ns.title == "HCraft" and SlashCmdList.HCRAFT and SLASH_HCRAFT1 == "/hcraft" and SLASH_HCRAFT2 == "/vcomm", "named HCraft: /hcraft, and the old /vcomm")
ns.UI.MinimapButton:FillTooltip(GameTooltip)
local hasRep = false
for _, line in ipairs(GameTooltip.lines) do if line:find("rep", 1, true) then hasRep = true end end
check(hasRep, "minimap tooltip shows reputation")
HCraft_OnAddonCompartmentEnter(nil, UIParent)
HCraft_OnAddonCompartmentClick(nil, "LeftButton")

-- auction house tabs: a column on the right of a Blizzard-like AH window that already has
-- Blizzard's three tabs plus another addon's four tabs along the bottom
local ahf = CreateFrame("Frame", "AuctionHouseFrame", UIParent)
ahf:SetSize(800, 540)
ahf:SetPoint("TOPLEFT", UIParent, "TOPLEFT", 20, -100)
ahf.Tabs = {}
for i, label in ipairs({ "Buy", "Sell", "Auctions" }) do
  local t = CreateFrame("Button", "TestAHTab" .. i, ahf)
  t:SetSize(90, 32)
  t:SetText(label)
  if i == 1 then t:SetPoint("TOPLEFT", ahf, "BOTTOMLEFT", 20, 2) else t:SetPoint("LEFT", ahf.Tabs[i - 1], "RIGHT", -15, 0) end
  ahf.Tabs[i] = t
end
local otherBox = CreateFrame("Frame", "TestAHOtherTabs", ahf)
otherBox:SetAllPoints(ahf)
local otherTabs = {}
for i, label in ipairs({ "Shopping", "Selling", "Cancelling", "Other" }) do
  local t = CreateFrame("Button", "TestAHOther" .. i, otherBox)
  t:SetSize(90, 32)
  t:SetText(label)
  t:SetPoint("LEFT", i == 1 and ahf.Tabs[3] or otherTabs[i - 1], "RIGHT", -15, 0)
  otherTabs[i] = t
end
AuctionHouseFrameDisplayMode = { Buy = { "CategoriesList", "SearchBar", "BrowseResultsFrame" }, Auctions = { "AuctionsFrame" } }
for _, key in ipairs({ "CategoriesList", "SearchBar", "BrowseResultsFrame", "AuctionsFrame" }) do
  ahf[key] = CreateFrame("Frame", nil, ahf)
  ahf[key]:SetAllPoints(ahf)
end
function ahf:SetDisplayMode(mode)
  if self.displayMode == mode then return end
  self.displayMode = mode
  for _, m in pairs(AuctionHouseFrameDisplayMode) do for _, k in ipairs(m) do self[k]:Hide() end end
  for _, k in ipairs(mode) do self[k]:Show() end
end
function ahf:GetDisplayMode() return self.displayMode end
ahf:SetDisplayMode(AuctionHouseFrameDisplayMode.Buy)
ahf.Tabs[1]:SetScript("OnClick", function() ahf:SetDisplayMode(AuctionHouseFrameDisplayMode.Buy) end)
ahf.BuyTab = ahf.Tabs[1]
function ahf:SetSearchText(text)
  if self.displayMode ~= AuctionHouseFrameDisplayMode.Buy then return false end
  self.searchText = text
  return true
end
ahf.SearchBar.SearchButton = CreateFrame("Button", nil, ahf.SearchBar)
ahf.SearchBar.SearchButton:SetScript("OnClick", function() ahf.searched = ahf.searchText end)
local otherView = CreateFrame("Frame", "TestAHOtherView", ahf)
otherView:SetAllPoints(ahf)
otherView:SetFrameLevel(500)

M.FireEvent("AUCTION_HOUSE_SHOW")
M.Advance(1)
local side1, side2 = _G.HCraftAHTab1, _G.HCraftAHTab2
check(side1 ~= nil and side2 ~= nil, "AH side tabs created")
check(side1:GetLeft() >= ahf:GetRight() - 2, "our tabs sit on the AH window's right side")
check(side2:GetTop() <= side1:GetBottom(), "second tab under the first")
local function Overlaps(a, b)
  return a:GetLeft() < b:GetRight() and b:GetLeft() < a:GetRight() and a:GetBottom() < b:GetTop() and b:GetBottom() < a:GetTop()
end
for _, t in ipairs(otherTabs) do check(not Overlaps(side1, t) and not Overlaps(side2, t), "no overlap with another addon's tab") end
for _, t in ipairs(ahf.Tabs) do check(not Overlaps(side1, t) and not Overlaps(side2, t), "no overlap with Blizzard's tabs") end
local AT = ns.UI.AuctionTabs
M.Click(side1)
M.Advance(0.5)
check(AT.panels.craftsman:IsShown(), "Craftsman panel opens from its tab")
check(not ahf.BrowseResultsFrame:IsShown() and not ahf.SearchBar:IsShown(), "Blizzard's Buy view is hidden while our tab is open")
check(ahf.selectedTab == 0, "no Blizzard tab looks selected")
check(AT.panels.craftsman:GetFrameLevel() > otherView:GetFrameLevel(), "panel drawn above the other addon's view")
check(Drawn(ns.UI.AuctionTabs.defs[1].table) > 0, "AH Craftsman table draws rows")
do
  local sentBefore = #M.sentSearches
  ns:Fire("AH_FULL_SCAN_FAILED")
  M.Advance(0.1)
  check(#M.sentSearches > sentBefore, "no full scan came: the open tab searches its rows instead")
  ns.AH:ClearQueue()
end
M.Click(otherTabs[2])
check(not AT.panels.craftsman:IsShown(), "another addon's tab hides our panel")
M.Click(side2)
M.Advance(0.3)
check(AT.panels.waylaid:IsShown() and Drawn(ns.UI.AuctionTabs.defs[2].table) > 0, "Waylaid panel opens with rows")
M.Click(side2)
check(not AT.panels.waylaid:IsShown(), "clicking the open tab again closes it")
check(ahf:GetDisplayMode() == AuctionHouseFrameDisplayMode.Buy and ahf.BrowseResultsFrame:IsShown(), "and brings Blizzard's view back")
M.Click(side1)
M.Click(ahf.Tabs[1])
check(not AT.panels.craftsman:IsShown() and ahf.BrowseResultsFrame:IsShown(), "a Blizzard tab hides our panel and shows its view")
for _, col in ipairs(AT.defs[1].table.columns) do check(col.key ~= "recipe", "no recipe column in the AH Craftsman tab") end
-- shift-click an item in our tab: Blizzard's Buy view, searching that item
M.Click(side1)
M.Advance(0.5)
local ct = AT.defs[1].table
local srf
for _, rf in ipairs(ct.rowFrames) do
  if rf.row and not rf.row.isHeader and rf.row.items and rf.row.items.item then srf = rf break end
end
for i, col in ipairs(ct.columns) do
  if col.key == "item" then M.cursorX = srf:GetLeft() + ct.colX[i].x + ct.colX[i].w / 2 end
end
if not M.items[srf.row.items.item] then M.AddItem(srf.row.items.item, "Test Crafted Item", false) end -- loaded on demand
M.shift = true
M.Click(srf)
M.shift = false
M.Advance(0.5)
check(ahf.searched == ns.U.ItemName(srf.row.items.item) and not AT.panels.craftsman:IsShown() and ahf.BrowseResultsFrame:IsShown(),
  "shift-click searches the item in Blizzard's Buy tab (" .. tostring(ahf.searched) .. ")")
check(AT.defs[2].table and ns.UI.CrateView.Favor(ns.Data.Crates[1]):find(ns.U.FavorIcon(), 1, true), "Waylaid Favor with its icon")
local unconfirmed = ns.UI.CrateView.Favor({ favor = 45, favorConfirmed = false })
check(unconfirmed:find("45", 1, true) and unconfirmed:find(ns.U.FavorIcon(), 1, true) and not unconfirmed:find("?", 1, true),
  "unconfirmed Favor is grey, with no ? to push it out of line")

-- buy dialog --------------------------------------------------------------------
local function LogHas(text)
  for _, line in ipairs(ns.db.log) do if line:find(text, 1, true) then return true end end
  return false
end
-- item rows as Forever sends them: { price each, how many one-item auctions at that price }
M.searchResults[264017] = { commodity = false, list = { { 2000, 32 }, { 12000, 1 }, { 13000, 1 } } }
M.searchResults[3388] = { commodity = false, list = { { 2100, 1 }, { 2600, 1 } } }
M.searchResults[765] = { commodity = true, list = { { 18, 50 }, { 22, 100 } } }
M.searchResults[248682] = { commodity = false, list = { { 500, 1 } } }
M.SetBag(0, {})
M.FireEvent("BAG_UPDATE_DELAYED")
M.Advance(1)
local BD = AT.BuyDialog
local Money = ns.U.Money
BD:Open("writ", ns.Writs:Get(264017))
local D = _G.HCraftBuyDialog
M.Advance(6)
check(BD:IsShown() and BD.parts.writ and BD.parts.item and not BD.parts.recipe, "dialog lists the writ and the item (recipe known)")
check(ns.Writs:IsDone(ns.Writs:Get(264017)) and BD.note == ns.L["You've done this order on this character: it can't be handed in again."],
  "an order this character has done: you can still buy it, and the dialog says it can't be handed in again")
check(BD:Quote(BD.parts.writ) == 2000 and BD:Quote(BD.parts.item) == 2100, "prices searched again: a writ costs its row's price, not 1/32 of it")
check(D.buyA:IsEnabled() and D.buyA:GetText() == ns.L["Buy Writ: %s"]:format(Money(2000)), "Buy Writ shows its price (" .. tostring(D.buyA:GetText()) .. ")")
check(D.buyB:IsEnabled() and D.buyB:GetText() == ns.L["Buy Item: %s"]:format(Money(2100)), "Buy Item shows its price")
local bought0 = #M.purchases
M.Click(D.buyA)
local last = M.purchases[#M.purchases]
check(#M.purchases == bought0 + 1 and last[1] == "bid" and last[2] == 264017 * 10 + 1 and last[3] == 2000,
  "one click buys one writ at the price on the button")
check(#M.blocked == 0, "WoW doesn't block it: the purchase call comes first in the click")
check(ns.Buy.state == "buying" and not D.buyA:IsEnabled() and not D.buyB:IsEnabled(), "both buttons wait while the AH answers")
M.Advance(1)
check(ns.Buy.state == "done" and BD.parts.writ.bought == 1 and BD.parts.writ.spent == 2000 and not D.buyA:IsEnabled(),
  "bought; the writ's button is off")
check(M.searchResults[264017].list[1][2] == 31 and LogHas("bought Craftsman's Writ"), "one writ of the row of 32 sold")
M.Advance(3)
check(ns.Pricing:Get(264017).t >= BD.openedAt and ns.Pricing:Cost(264017, 1) == 2000, "searched again after buying")
M.Click(D.buyB)
M.Advance(1)
check(M.CountPurchases("bid") == 2 and M.purchases[#M.purchases][3] == 2100 and BD.parts.item.bought == 1, "Buy Item: one click")
local two = ns.Buy:Offer(3388, 2)
check(two and two.qty == 1 and two.left == 2 and two.auctionID, "items needed twice are bought one auction per click")
-- a purchase that isn't made straight from a click: WoW blocks it, and the dialog says what to do
ns.Buy:Send({ itemID = 3388, qty = 1, price = 2600, each = 2600, auctionID = 33882, key = "item" })
check(#M.blocked == 1 and ns.Buy.state == "failed" and ns.Buy.message:find("PlaceBid()", 1, true), "a purchase without a click is blocked and reported")
check(LogHas("purchase blocked: PlaceBid(); C_AuctionHouse.PlaceBid is Blizzard's own"), "the block is logged")
-- crate dialog: a commodity bundle is bought in one click when the AH's price is the button's
local herbsCrate
for _, c in ipairs(ns.Data.Crates) do if c.short == "Apprentice Herbs" then herbsCrate = c end end
BD:Open("crate", herbsCrate)
M.Advance(8)
check(BD.parts.crate and BD.parts.bundle and BD.parts.bundle.itemID == 765 and BD:Quote(BD.parts.bundle) == 360, "crate dialog: the crate and the cheapest bundle, freshly priced")
check(D.buyA:GetText() == ns.L["Buy Crate: %s"]:format(Money(500)) and D.buyB:GetText() == ns.L["Buy Bundle: %s"]:format(Money(360)), "Buy Crate and Buy Bundle show their prices")
check(ns.Buy.state == "idle", "a new dialog starts without the old message")
M.Click(D.buyB)
check(ns.Buy.state == "quoting" and M.CountPurchases("start") == 1 and #M.blocked == 1, "the click asks the AH for its price")
M.Advance(1)
check(M.CountPurchases("confirm") == 1 and ns.Buy.state == "done" and BD.parts.bundle.bought == 20, "the AH's price is the button's: bought without a second click")
-- the AH's price is higher than the button: cancelled, and the button shows the new price
M.quoteFactor = 3
BD:Open("crate", herbsCrate)
M.Advance(8)
local before = BD:Quote(BD.parts.bundle)
M.Click(D.buyB)
M.Advance(1)
check(ns.Buy.state == "repriced" and M.CountPurchases("cancel") >= 1 and M.CountPurchases("confirm") == 1, "a higher price from the AH is cancelled, not paid")
check(D.buyB:GetText() == ns.L["Buy Bundle: %s"]:format(Money(before * 3)), "the button shows the AH's new price (" .. tostring(D.buyB:GetText()) .. ")")
M.Click(D.buyB)
M.Advance(1)
check(M.CountPurchases("confirm") == 2 and ns.Buy.state == "done", "a second click buys at the price it showed")
M.quoteFactor = 1
M.Click(D.buyA)
M.Advance(1)
check(BD.parts.crate.bought == 1 and M.purchases[#M.purchases][3] == 500, "Buy Crate: one click")
-- shift-click a row: Blizzard's Buy tab searches it (where buying always works)
M.shift = true
M.Script(D.rows[2], "OnMouseUp", "LeftButton")
M.shift = false
check(ahf.searched == ns.U.ItemName(765), "shift-click on a row searches it in Blizzard's Buy tab")
-- receipt route: the dialog buys the cheapest empty crate, searched again first
ns.Pricing:Store(248692, { { unit = 300, qty = 1, single = true } }, "test")
M.searchResults[248692] = { commodity = false, list = { { 300, 2 } } }
BD:Open("receipt", ns.Data.SUPPLY)
M.Advance(10)
check(BD.parts.crate and BD.parts.crate.itemID == 248692 and not BD.parts.bundle and BD:Quote(BD.parts.crate) == 300,
  "receipt dialog: the cheapest crate, searched again (" .. tostring(BD.parts.crate and BD.parts.crate.itemID) .. ")")
check(D.buyA:IsShown() and D.buyA:GetText() == ns.L["Buy Crate: %s"]:format(Money(300)) and not D.buyB:IsShown(), "one button: Buy Crate")
BD:Close()
check(not D:IsShown(), "dialog closes")
check(LogHas("other tab TestAHOther1 'Shopping'") and LogHas("our tab HCraftAHTab1"), "AH layout written to the log")

-- slash commands
for _, cmd in ipairs({ "writs", "rep", "prices", "help", "minimap", "minimap" }) do SlashCmdList.HCRAFT(cmd) end
SlashCmdList.HCRAFT("validate")
M.Advance(12)

---------------------------------------------------------------------------
section("item tooltips")
---------------------------------------------------------------------------
local function Hover(id) return table.concat(M.HoverItem(id), "\n") end
local wt = Hover(264017)
check(wt:find(ns.title, 1, true), "writ item tooltip has our section")
check(wt:find("Rewards", 1, true) and wt:find("+175", 1, true), "writ tooltip: reputation")
check(wt:find("Cost to finish  (AH ", 1, true), "writ tooltip: cost with the price age")
check(wt:find("Writ |", 1, true) and wt:find("each)", 1, true), "writ tooltip: writ and crafted item priced, per unit")
check(wt:find("Recipe |", 1, true) and wt:find("known", 1, true), "writ tooltip: recipe known")
check(wt:find("Rep per gold", 1, true), "writ tooltip: rep per gold")
M.SetBag(0, {
  [1] = { itemID = 248682, count = 1, tooltip = { "Silverleaf: 12/20" } },
  [2] = { itemID = 765, count = 3 },
  [3] = { itemID = 248700, count = 1 },
  [4] = { itemID = 248549, count = 1 },
})
M.FireEvent("BAG_UPDATE_DELAYED")
M.Advance(1)
local ct = Hover(248682)
check(ct:find("Fill with ONE bundle", 1, true), "crate tooltip lists the bundles")
check(ct:find("15/20", 1, true) and ct:find("each)", 1, true), "partial bundle: have/need and the missing part priced per unit")
check(ct:find("Cheapest to finish", 1, true) and ct:find("Per Favor", 1, true), "crate tooltip: cheapest to finish and per Favor")
check(Hover(248700):find("Sealed and ready", 1, true), "sealed crate tooltip says where to hand it in")
check(Hover(248549):find("Read the label", 1, true), "unread crate tooltip")
check(not Hover(765):find(ns.title, 1, true), "other items' tooltips untouched")

---------------------------------------------------------------------------
section("waypoints to customers")
---------------------------------------------------------------------------
do
local Wr = ns.Writs
local wmb = Wr:Get(264076) -- Wicked Mithril Blade: Mukomonji, Swamp of Sorrows
local loc = Wr:Location(wmb)
check(loc and loc.mapID == 1435 and math.abs(loc.x - 0.624) < 1e-9 and math.abs(loc.y - 0.529) < 1e-9 and loc.source == "guide",
  "built-in spot, on the zone's map")
check(Wr:SpotText(wmb) == "62.4, 52.9", "the spot as text")
check(Wr:Location(Wr:Get(264110)).mapID == 2548, "Riverglades (new in Forever) has its map ID built in")
-- a zone with no built-in map ID: found by name among the continent's zones
M.maps[1960] = { name = "Mount Hyjal", mapType = 3, parent = 1414 }
local hloc = Wr:Location(Wr:Get(264139)) -- Field Repair Bot 74A: Kaylaena Springwhisper, Mount Hyjal
check(hloc and hloc.mapID == 1960 and ns.db.zoneMaps["Mount Hyjal"] == 1960, "Mount Hyjal's map ID found by its name")
M.waypoint, M.supertracked = nil, false
check(Wr:SetWaypoint(wmb) and M.waypoint and M.waypoint.uiMapID == 1435 and M.supertracked, "waypoint set and tracked")
check(LogHas("waypoint set: Mukomonji, Swamp of Sorrows (62.4, 52.9)"), "where the pin went, in chat")
Wr:SetWaypoint(Wr:Get(264116))
check(LogHas("Archmage Xylem's tower"), "a tip about the customer comes with the waypoint")
-- the quest's map marker when nothing else is known, except where players report it wrong
M.questLog = { { questID = 94342, mapID = 1434 }, { questID = 94347, mapID = 1423 } }
local mloc = Wr:Location(Wr:Get(264142)) -- Tranquil Mechanical Yeti: no built-in spot
check(mloc and mloc.source == "marker" and mloc.mapID == 1434, "the quest's map marker as a last resort")
check(Wr:Location(Wr:Get(264147)) == nil and Wr:Note(Wr:Get(264147)):find("Light's Hope Chapel", 1, true),
  "no pin from a marker players report wrong (Wicked Leather Bracers), and a tip instead")
M.questLog = {}
M.waypoint = nil
check(not Wr:SetWaypoint(Wr:Get(264130)) and M.waypoint == nil and LogHas("no map position known yet"), "an unknown customer: no pin, and it says so")
-- your own turn-in spot (on the zone's map, not a building's) and your reputation bonus
M.maps[1951] = { name = "Stagalbog Hut", mapType = 5, parent = 1435 }
M.playerMap = 1951
M.playerPos = { [1951] = { 0.5, 0.5 }, [1435] = { 0.6244, 0.5291 } }
M.questTitles[94276] = "Craftsman's Writ: Wicked Mithril Blade"
M.questID, M.npc, M.zone = 94276, "Mukomonji", "Swamp of Sorrows"
M.FireEvent("QUEST_COMPLETE")
M.FireEvent("QUEST_TURNED_IN", 94276, 0, 0)
M.factions[FID].currentStanding = M.factions[FID].currentStanding + 248 -- 225 + 10% bonus
M.FireEvent("UPDATE_FACTION")
M.Advance(1)
local pos = ns.db.writs[264076].pos
check(pos and pos.m == 1435 and pos.x == 0.624 and pos.y == 0.529, "the spot you handed it in at is saved, on the zone's map")
check(Wr:Location(wmb).source == "yours", "and used first")
check(ns.char.tierRep.E == 248 and ns.char.repBonus == 1.1, "this character's Expert reputation and its +10% bonus learned")
local r1, o1, s1 = Wr:GetRep(wmb)
local r2, o2, s2 = Wr:GetRep(Wr:Get(264116))
check(r1 == 248 and o1 and s1 == "yours", "Expert writs: what you got")
check(r2 == 330 and not o2 and s2 == "bonus", "Artisan writs: the guide value plus your bonus (" .. tostring(r2) .. ")")
check(Wr:ReceiptRep() == 55, "a receipt's 50 rep, plus your bonus")
-- /hcraft way: the writ in your bags whose customer is nearest
M.AddItem(264100, "Craftsman's Writ: Big Voodoo Mask")
M.SetBag(0, { [1] = { itemID = 264017, count = 1 }, [2] = { itemID = 264100, count = 1 } })
M.SetBag(1, {})
M.FireEvent("BAG_UPDATE_DELAYED")
M.Advance(1)
M.waypoint = nil
SlashCmdList.HCRAFT("way")
check(M.waypoint and M.waypoint.uiMapID == 1435, "/hcraft way: the writ for the zone you're in")
-- Alt-click a writ row; its tooltip says so
if not ns.UI.MainWindow:IsShown() then ns.UI.MainWindow:Toggle() end
ns.UI.MainWindow:Select("writs")
local wtab = ns.UI.Tabs[1]
wtab.state.search = "Big Voodoo Mask"
wtab:Refresh()
M.Advance(0)
local arf
for _, rf in ipairs(wtab.table.rowFrames) do
  if rf.row and rf.row.writ and rf.row.writ.itemID == 264100 then arf = rf end
end
for i, col in ipairs(wtab.table.columns) do
  if col.key == "name" then M.cursorX = arf:GetLeft() + wtab.table.colX[i].x + wtab.table.colX[i].w / 2 end
end
M.Script(arf, "OnEnter")
M.Advance(0.2)
local rowTip = table.concat(GameTooltip.lines, "\n")
check(rowTip:find("Alt-click: waypoint to the customer", 1, true) and rowTip:find("62.4, 52.9", 1, true), "row tooltip: the customer's spot and Alt-click")
M.Script(arf, "OnLeave")
M.waypoint = nil
M.alt = true
M.Click(arf)
M.alt = false
check(M.waypoint and M.waypoint.uiMapID == 1435, "Alt-click on a writ sets the waypoint")
wtab.state.search = nil
wtab:Refresh()
-- a copy of an order you've done: it can't be handed in again, the Forger's Quill can rewrite it
local spare0 = Wr:Summary().spare -- the Troll's Blood order in the bags was handed in above
M.completed[94300] = true
local doneTip = Hover(264100)
check(doneTip:find("done (each order once per character)", 1, true) and doneTip:find("to rewrite this copy into another random", 1, true),
  "done: the status and the quill tip")
check(spare0 == 1 and Wr:Summary().spare == 2 and Wr:NearestReady() == nil, "a done copy is a spare, and /hcraft way skips it")
M.completed[94300] = nil
-- a big reward against an old value doesn't become a bonus (what 0.4.1 got wrong)
local before = ns.char.repBonus
local ss0 = ns.char.tierRep.J
M.questTitles[94215] = "Craftsman's Writ: Free Action Potion"
M.questID, M.npc, M.zone = 94215, "Sos'mol", "Alterac Mountains"
M.FireEvent("QUEST_COMPLETE")
M.FireEvent("QUEST_TURNED_IN", 94215, 0, 0)
M.factions[FID].currentStanding = M.factions[FID].currentStanding + 525 -- three times the value HCraft knows
M.FireEvent("UPDATE_FACTION")
M.Advance(1)
check(ns.char.repBonus == before and ns.char.tierRep.J == 525 and LogHas("has Blizzard changed it?"), "kept for its tier, not turned into a bonus, and logged")
ns.char.tierRep.J = ss0
end

---------------------------------------------------------------------------
section("receipts, containers, Shipping Label, Forger's Quill")
---------------------------------------------------------------------------
do
local Wr = ns.Writs
local S = ns.Data.SUPPLY
M.AddItem(S.receipt, "Forged Delivery Receipt")
M.AddItem(S.container, "Notarized Shipping Container")
M.AddItem(S.quill, "Forger's Quill")
M.AddItem(S.labels[1], "Shipping Label")
local cid, cprice = ns.Crates:CheapestCrate()
local low = math.huge
for _, id in ipairs(ns.Crates:EmptyCrateIDs()) do low = math.min(low, ns.Pricing:Cost(id, 1) or math.huge) end
check(cid and cprice == low, "the cheapest empty crate on the AH (" .. tostring(cprice) .. ")")
local rg = ns.UI.AuctionTabs.ReceiptGroup()
local rrow = rg and rg.rows[1]
check(rg and rg.title:find("rep per empty crate", 1, true) and rrow.cells.rep:find("+55", 1, true), "the receipt route in the Craftsman tab, with your bonus")
check(math.abs(rrow.sort.rpg - 55 / (cprice / 10000)) < 1e-9 and not rrow.dim, "its reputation per gold, usable at Friendly")
M.SetBag(1, {
  [1] = { itemID = S.container, count = 2 }, [2] = { itemID = S.receipt, count = 3 },
  [3] = { itemID = S.quill, count = 1 }, [4] = { itemID = S.labels[1], count = 1 },
})
M.FireEvent("BAG_UPDATE_DELAYED")
M.Advance(1)
local ss = Wr:Summary()
check(ss.containers == 2 and ss.containerRep == 110 and ss.receipts == 3 and ss.quills == 1 and ss.label == "carried", "supply items in bags counted")
ns.UI.MainWindow:UpdateHeader()
local header = _G.HCraftFrame.infoText:GetText()
check(header:find("Containers to hand in: 2 (+110 rep)", 1, true) and header:find("Shipping Label in your bags", 1, true), "the header shows rep waiting in your bags")
GameTooltip:SetOwner(UIParent)
ns.UI.MinimapButton:FillTooltip(GameTooltip)
local mmTip = table.concat(GameTooltip.lines, "\n")
check(mmTip:find("Containers to hand in | 2  (+110 rep)", 1, true) and mmTip:find("Forger's Quill | 1", 1, true), "minimap tooltip: containers and quills")
check(Hover(S.receipt):find("Use it on any empty Waylaid Crate", 1, true), "receipt tooltip: how it works")
check(Hover(S.container):find("+55 rep", 1, true), "container tooltip: the rep it gives")
check(Hover(S.quill):find("Rewrites a Craftsman's Writ", 1, true), "quill tooltip")
check(Hover(S.labels[1]):find("+2,000 rep", 1, true), "Shipping Label tooltip")
M.SetBag(1, {})
M.FireEvent("BAG_UPDATE_DELAYED")
M.Advance(1)
check(Wr:LabelState() == "todo", "Shipping Label not handed in yet on this character")
M.completed[FACTION.labelQuest] = true
check(Wr:LabelState() == nil, "and done once its quest is")
-- the one-time quests after the label (December 8, 2026): their IDs are built in (Wowhead, Dec 10)
local function Step(key) for _, st in ipairs(Wr:SupplyQuests()) do if st.key == key then return st end end end
local HIRED, SPECIAL = FACTION.hiredQuest, FACTION.specialQuest
check(HIRED and SPECIAL and HIRED ~= SPECIAL, "both quest IDs built in")
check(Step("label").state == "done" and Step("hired").state == "open" and Step("special").state == "locked",
  "label done; You're Hired! open; Special Deliveries after it")
check(Step("hired").rep == 3300, "its rep with your bonus (" .. Step("hired").rep .. ")")
M.questLog = { { questID = HIRED, title = "You're Hired!", rewards = { 262888 }, objectives = { { 1, 3 } } } }
check(Step("hired").state == "active" and Wr:SupplyQuestStatus(Step("hired")):find("1/3 crates", 1, true), "in your log: 1/3 crates")
M.questLog[1].objectives, M.questLog[1].ready = { { 3, 3 } }, true
ns.UI.MainWindow:UpdateHeader()
check(_G.HCraftFrame.infoText:GetText():find("You're Hired! is complete: hand it in for +3,300 rep", 1, true), "the header says to hand it in")
M.questLog = {}
M.completed[HIRED] = true
local sp = Step("special")
check(Step("hired").state == "done" and sp.state == "open" and sp.have == math.min(3, Wr:DoneCount()), "Special Deliveries next; the writs you've done count")
M.questLog = { { questID = SPECIAL, title = "Special Deliveries", choices = { 262888, 262889, 262890 }, objectives = { { 2, 3 } } } }
check(Step("special").state == "active" and Wr:SupplyQuestStatus(Step("special")):find("2/3 writs delivered", 1, true), "Special Deliveries in your log, with its progress")
GameTooltip:SetOwner(UIParent)
ns.UI.MinimapButton:FillTooltip(GameTooltip)
local qtip = table.concat(GameTooltip.lines, "\n")
check(qtip:find("One-time supply quests", 1, true) and qtip:find("2/3 writs delivered", 1, true), "minimap tooltip: the supply quests")
M.questLog = {}
-- a quest that looks like one of them under another ID: the built-in ID stays, and it's logged
M.questID, M.questRewards, M.questChoices = 98301, { 262888 }, {}
M.FireEvent("QUEST_DETAIL")
check((ns.db.supplyQuests[SIDE] or {}).hired == nil and Wr:SupplyQuestID("hired") == HIRED and LogHas("looks like hired"),
  "the built-in ID stays; the look-alike is logged")
-- without built-in IDs (a quest chain HCraft doesn't know yet), it recognises them by their rewards or names
FACTION.hiredQuest, FACTION.specialQuest = nil, nil
M.completed[HIRED] = nil
check(Step("hired").state == "unknown", "an unknown ID: if not done yet")
M.FireEvent("QUEST_DETAIL") -- 98301, with a Sealed Journeyman's Writ
check(ns.db.supplyQuests[SIDE].hired == 98301 and Step("hired").state == "open", "recognised in the quest window by its Sealed Journeyman's Writ")
M.questLog = { { questID = 98302, title = "Special Deliveries", choices = { 262888, 262889, 262890 }, objectives = { { 2, 3 } } } }
M.FireEvent("QUEST_ACCEPTED", 98302)
M.Advance(11)
check(ns.db.supplyQuests[SIDE].special == 98302, "and in your log by its choice of sealed writs")
M.questLog = {}
ns.db.supplyQuests[SIDE].special = nil
M.completed[98301], M.completed[98302] = true, true
M.questTitles[98302] = "Special Deliveries"
M.questUncached[98302] = true
Wr:FindSupplyQuestsByTitle()
M.Advance(5)
check(ns.db.supplyQuests[SIDE].special == 98302 and Step("special").state == "done", "a quest done earlier, found by its title")
FACTION.hiredQuest, FACTION.specialQuest = HIRED, SPECIAL
ns.db.supplyQuests[SIDE] = nil
M.completed[98301], M.completed[98302] = nil, nil
M.completed[HIRED], M.completed[SPECIAL] = true, true
GameTooltip:SetOwner(UIParent)
ns.UI.MinimapButton:FillTooltip(GameTooltip)
check(not table.concat(GameTooltip.lines, "\n"):find("One-time supply quests", 1, true), "all done: the section goes away")
check(Hover(S.labels[1]):find("two more one-time quests", 1, true), "the label's tooltip mentions the quests after it")
M.questRewards, M.questChoices = {}, {}
end

---------------------------------------------------------------------------
section("crate Favor from your turn-ins; bundles the crate refuses")
---------------------------------------------------------------------------
do
M.SetBag(0, { [1] = { itemID = 248700, count = 1 } }) -- a sealed Expert Fabrics crate
M.FireEvent("BAG_UPDATE_DELAYED")
M.Advance(1)
M.SetBag(0, {}) -- handed in
M.FireEvent("BAG_UPDATE_DELAYED")
M.GainFavor(30)
M.Advance(5)
check(fabrics.favor == 30 and fabrics.favorSource == "yours" and ns.db.crateFavor[fabrics.key].n == 1, "a crate's Favor learned from its turn-in")
M.AddItem(299999, "Sealed Waylaid Crate: Artisan Ore")
local aore, atex
for _, c in ipairs(ns.Data.Crates) do
  if c.short == "Artisan Ore" then aore = c end
  if c.short == "Artisan Textiles" then atex = c end
end
check(not aore.favorConfirmed and aore.favor == 20, "Artisan Favor not confirmed yet")
M.SetBag(0, { [1] = { itemID = 299999, count = 2 } })
M.FireEvent("BAG_UPDATE_DELAYED")
M.Advance(1)
check(ns.Crates:Status(aore).sealed == 2, "sealed Artisan crates found by name")
M.SetBag(0, { [1] = { itemID = 299999, count = 1 } })
M.FireEvent("BAG_UPDATE_DELAYED")
M.GainFavor(25)
M.Advance(5)
check(aore.favor == 25 and aore.favorConfirmed and aore.silver == 1250, "an Artisan turn-in confirms its Favor")
check(atex.favor == 25 and atex.favorConfirmed and atex.favorSource == "similar", "and the tier's other gathered-goods crates take it")
check(LogHas("Artisan Ore pays 25"), "and says so")
M.SetBag(0, {})
M.FireEvent("BAG_UPDATE_DELAYED")
M.GainFavor(50)
M.Advance(5)
check(aore.favor == 25 and ns.db.crateFavor[aore.key].bonus == 1, "a doubled payout (Performance Bonus) doesn't change it")
M.SetBag(0, { [1] = { itemID = 299999, count = 1 } })
M.FireEvent("BAG_UPDATE_DELAYED")
M.Advance(1)
local nBefore = ns.db.crateFavor[aore.key].n
M.SetBag(0, {})
M.FireEvent("BAG_UPDATE_DELAYED")
M.GainFavor(25)
M.GainFavor(50)
M.Advance(5)
check(ns.db.crateFavor[aore.key].n == nBefore, "two Favor gains with one crate: can't tell which paid what, not counted")
-- Apprentice Textiles: players report the crate refuses 40 Linen Cloth
local ltex
for _, c in ipairs(ns.Data.Crates) do if c.short == "Apprentice Textiles" then ltex = c end end
M.AddItem(2589, "Linen Cloth")
M.AddItem(2318, "Light Leather")
M.SetBag(0, { [1] = { itemID = 2589, count = 40 } })
M.FireEvent("BAG_UPDATE_DELAYED")
M.Advance(1)
local lst = ns.Crates:Status(ltex)
check(lst.options[1].have == 40 and lst.state ~= "full" and lst.bestIndex == 2, "40 Linen Cloth isn't a full bundle: the crate refuses it")
ns.Pricing:Store(2589, { { unit = 1, qty = 100 } }, "test")
ns.Pricing:Store(2318, { { unit = 50, qty = 100 } }, "test")
check(ns.Crates:Cost(ltex, lst).cheapestMissingIndex == 2, "the cheapest bundle is never the Linen one")
check(ns.UI.CrateView.Bundles(ltex, lst):find(ns.U.ICON_CROSS, 1, true), "the refused bundle is crossed out")
local ltid = ns.Items:GetID(ltex.name)
check(ltid and Hover(ltid):find("the crate refuses it", 1, true), "crate tooltip: the refused bundle")
M.SetBag(0, {})
M.FireEvent("BAG_UPDATE_DELAYED")
M.Advance(1)
end

---------------------------------------------------------------------------
section("log")
---------------------------------------------------------------------------
check(LogHas("===== session start: " .. ns.title) and LogHas("character Vlasky Horezu") and LogHas("addons loaded: HCraft"), "session header")
check(LogHas("AH tabs set up on AuctionHouseFrame (right-side tabs)"), "AH setup logged")
check(LogHas("[AH] full scan:") and LogHas("Full scan done"), "full scan logged")
check(LogHas("vendor scan: " .. FACTION.vendors.Alchemy), "vendor scan logged")
check(LogHas("turned in Lesser Troll's Blood Elixir"), "turn-in logged")
check(LogHas("quest 94241 is 'Some Other Quest'") and LogHas("writ quest IDs: "), "quest ID check logged")
check(LogHas("writs done on this character:"), "done writs logged")
local ran = false
ns:Subscribe("TEST_MESSAGE", function() error("boom") end)
ns:Subscribe("TEST_MESSAGE", function() ran = true end)
local errorsBefore = #M.errors
ns:Fire("TEST_MESSAGE")
check(ran, "a failing handler doesn't stop the next one")
check(LogHas("[E] TEST_MESSAGE:") and LogHas("boom"), "error written to the log")
check(#M.errors == errorsBefore + 1, "error still passed on to the error handler (BugSack)")
M.Script(_G.HCraftMinimapButton, "OnClick", "LeftButton") -- errors in UI scripts are caught too
ns:Print("|cff40ff40green|r text")
check(LogHas("[I] green text"), "chat output logged without colour codes")
SlashCmdList.HCRAFT("diag")
check(LogHas("----- diagnostics -----") and LogHas("table 'writs': visible=") and LogHas("supply faction: " .. SIDE), "diagnostics written")
check(LogHas("AH window AuctionHouseFrame"), "diagnostics include the AH layout")
SlashCmdList.HCRAFT("save")
check(M.reloads == 1, "/hcraft save reloads the UI so WoW writes the log")
for i = 1, 3500 do ns:Log("D", "filler", i) end
check(#ns.db.log <= 3200 and LogHas("filler 3500") and not LogHas("filler 1 "), "log stays bounded, newest kept")

-- errors inside handlers are caught and logged (as in game), so check none slipped by
local unexpected = {}
for _, e in ipairs(M.errors) do
  if not e:find("boom", 1, true) then unexpected[#unexpected + 1] = e end
end
check(#unexpected == 0, "no unexpected Lua errors:\n" .. table.concat(unexpected, "\n"))

print(("ALL TESTS PASSED: %d checks"):format(passed))
