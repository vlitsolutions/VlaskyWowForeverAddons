-- Scenario tests for VlaskyCommerce, run by run_tests.py against wow_mock.lua.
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
-- some items known to the client
M.AddItem(264017, "Craftsman's Writ: Lesser Troll's Blood Elixir")
M.AddItem(264118, "Craftsman's Writ: Greater Fire Protection Potion", false) -- needs loading
M.AddItem(765, "Silverleaf")
M.AddItem(2447, "Peacebloom")
M.AddItem(90001, "Lesser Troll's Blood Elixir")
M.AddItem(248680, "Waylaid Crate: Apprentice Herbs")
M.AddItem(248700, "Sealed Waylaid Crate: Expert Fabrics")
M.AddItem(248549, "Waylaid Crate")
M.AddItem(262888, "Sealed Journeyman's Writ")
M.AddItem(284584, "Coin Pouch")

M.FireEvent("ADDON_LOADED", "VlaskyCommerce")
M.FireEvent("PLAYER_LOGIN")
M.Advance(3)
check(ns.db ~= nil and ns.char ~= nil, "saved variables initialised")
check(#ns.Writs:All() == 150, "150 writs (got " .. #ns.Writs:All() .. ")")
check(#ns.Data.Crates == 30, "30 crate types")
check(#ns.Data.Recipes > 290, "recipe seed list loaded (" .. #ns.Data.Recipes .. ")")
check(ns.db.factionIDs[SIDE] == FID, "faction ID found")
local d = ns.Reputation:Get()
check(d and d.standing == "Friendly" and d.cur == 1250 and d.need == 6000, "standing parsed")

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
check(byTitle["Stranglethorn Vale"].rep == 75, "STV is a 75-rep zone")
check(byTitle["Stranglethorn Vale"].continent == "Eastern Kingdoms", "STV is in the Eastern Kingdoms")
check(byTitle["Moonglade"] and byTitle["Moonglade"].rep == 125 and #byTitle["Moonglade"].writs == 5, "Moonglade 125 x5")
check(byTitle["Winterspring"] and byTitle["Winterspring"].rep == 200 and #byTitle["Winterspring"].writs == 4, "Winterspring 200 x4")
check(byTitle["Alterac Mountains"] and #byTitle["Alterac Mountains"].writs == 6, "Alterac has 6 writs incl. Ogre's Strength")
-- Kalimdor groups sort before the Eastern Kingdoms
local firstEK, lastKal
for i, g in ipairs(groups) do
  if g.continent == "Kalimdor" then lastKal = i end
  if g.continent == "Eastern Kingdoms" and not firstEK then firstEK = i end
end
check(lastKal < firstEK, "Kalimdor zones listed first")
check(#ns.Writs:Filter({ rep = 200 }) == 45, "rep 200 filter")
check(#ns.Writs:Filter({ rep = 75, zone = "continent:Kalimdor" }) == 15, "75 rep in Kalimdor = Ashenvale+Stonetalon+Thousand Needles")
check(#ns.Writs:Filter({ zone = "Stranglethorn Vale" }) == 5, "zone filter")
check(#ns.Writs:Filter({ prof = "Engineering", rep = 125 }) == 12, "profession + rep filter")
check(#ns.Writs:Filter({ search = "kixxle" }) == 5, "search by customer")
local repGroups = ns.Writs:Group(ns.Writs:All(), "rep")
check(#repGroups == 3 and repGroups[1].key == "rep:J", "group by reputation tier")

---------------------------------------------------------------------------
section("bags: writs, crafted items, crates")
---------------------------------------------------------------------------
M.SetBag(0, {
  [1] = { itemID = 264017, count = 1, questID = 70001 },
  [2] = { itemID = 90001, count = 1 },
  [3] = { itemID = 248680, count = 1, tooltip = { "Silverleaf: 12/20" } },
  [4] = { itemID = 765, count = 8 },
  [5] = { itemID = 248700, count = 1 },
  [6] = { itemID = 248549, count = 2 },
  [7] = { itemID = 262888, count = 3 },
})
M.FireEvent("BAG_UPDATE_DELAYED")
M.Advance(1)
local stv = ns.Writs:Get(264017)
check(stv.questID == 70001, "quest ID learned from the bag item")
check(ns.Items:GetID("Lesser Troll's Blood Elixir") == 90001, "crafted item ID learned by name")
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
check(s.ready == 1 and s.readyRep == 75 and s.sealed.J == 3, "writ summary in bags")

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
M.factions[FID].currentStanding = 4325
M.FireEvent("UPDATE_FACTION")
M.Advance(1)
check(ns.Writs:IsDoneToday(stv), "writ marked delivered today")
local l = ns.db.writs[264017]
check(l.rep and l.rep.n == 1 and l.rep.sum == 75, "rep recorded after the turn-in")
check(l.zone == "Stranglethorn Vale" and l.npc == "Short John Mithril", "zone and customer learned")
check(ns.Reputation:GainedToday() == 75, "today's rep")
-- reputation arriving before the turn-in event
local other = ns.Writs:Get(264035)
M.questTitles[70002] = "Craftsman's Writ: Gnomish Universal Remote"
M.questID = 70002
M.FireEvent("QUEST_COMPLETE")
M.factions[FID].currentStanding = 4400
M.FireEvent("UPDATE_FACTION")
M.FireEvent("QUEST_TURNED_IN", 70002, 0, 0)
M.Advance(1)
check(ns.db.writs[264035].rep and ns.db.writs[264035].rep.sum == 75, "rep recorded when it arrives first")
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
check(sum.doneToday == 2 and sum.repToday == 150, "summary after turn-ins")
-- daily reset rolls over
M.Advance(7 * 3600)
M.resetIn = 23 * 3600
check(not ns.Writs:IsDoneToday(other), "new day: writ available again")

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

---------------------------------------------------------------------------
section("auction house: full scan, name learning, refresh, timeouts")
---------------------------------------------------------------------------
M.AddItem(91000, "Recipe: Lesser Troll's Blood Elixir")
M.AddItem(92000, "Waylaid Crate: Expert Ore", false) -- name not cached: learned via item load
M.auctions = {
  { name = "Silverleaf", count = 20, buyout = 400, itemID = 765 },
  { name = "Silverleaf", count = 5, buyout = 75, itemID = 765 },
  { name = "Craftsman's Writ: Lesser Troll's Blood Elixir", count = 1, buyout = 12000, itemID = 264017 },
  { name = "Lesser Troll's Blood Elixir", count = 1, buyout = 2500, itemID = 90001 },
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
check(ns.Items:GetID("Waylaid Crate: Expert Ore") == 92000, "crate ID learned via item data load")
check(ns.Pricing:Get(92000) and ns.Pricing:Get(92000).min == 800, "crate priced after load")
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
check(wc.total == 12000 + 2500 + 9000 and wc.complete, "writ total with recipe")
M.knownRecipes = { [91000] = true }
wc = ns.Pricing:WritCost(stv)
check(wc.recipeKnown and wc.total == 14500, "known recipe not added")
check(wc.repPerGold and math.abs(wc.repPerGold - 75 / 1.45) < 0.01, "rep per gold")

-- targeted refresh with a commodity, an item and one that never answers
M.searchResults[765] = { commodity = true, list = { { 18, 50 }, { 22, 100 } } }
M.searchResults[90001] = { commodity = false, list = { { 2100, 1 }, { 2600, 1 } } }
M.searchResults[2447] = false
ns.AH:SetPaused(false)
local added = ns.AH:QueueSearch({ 765, 90001, 2447, 765 })
check(added == 3, "duplicates ignored")
M.Advance(60)
check(ns.Pricing:Get(765).src == "search" and ns.Pricing:Get(765).min == 18, "commodity refreshed")
check(ns.Pricing:Get(90001).min == 2100, "item refreshed")
local tries = 0
for _, id in ipairs(M.sentSearches) do if id == 2447 then tries = tries + 1 end end
check(tries == 3, "no-answer item tried 1 + 2 retries (got " .. tries .. ")")
check(ns.AH:QueueLength() == 0, "queue drained")
-- closing the AH stops everything
ns.AH:QueueSearch({ 2770, 2771 })
M.FireEvent("AUCTION_HOUSE_CLOSED")
check(ns.AH:QueueLength() == 0, "queue cleared on close")

---------------------------------------------------------------------------
section("vendor scan")
---------------------------------------------------------------------------
M.npc = FACTION.vendors.Alchemy
M.merchant = {
  { name = "Recipe: Mender's Potion", itemID = 93000, cost = 45, tooltip = { "Requires " .. FACTION.name .. " - Friendly", "Requires Alchemy (130)" } },
  { name = "Recipe: Elixir of the Grizzly", itemID = 93001, cost = 240, tooltip = { "Requires " .. FACTION.name .. " - Honored", "Already known" } },
}
M.FireEvent("MERCHANT_SHOW")
M.Advance(1)
local recipes, scan = ns.Vendor:GetRecipes("Alchemy")
check(scan and #recipes == 2, "vendor list replaces the guide list")
check(recipes[1].rep == "Friendly" and recipes[1].cost == 45 and recipes[1].skill == 130, "vendor gate, cost, skill parsed")
check(recipes[2].known, "known recipe from tooltip")
check(ns.Items:GetID("Recipe: Mender's Potion") == 93000, "recipe item ID learned at the vendor")
local guide = ns.Vendor:GetRecipes("Tailoring")
check(#guide == 67 and guide[1].source == "guide", "tailoring from guide (" .. #guide .. ")")

---------------------------------------------------------------------------
section("UI smoke test")
---------------------------------------------------------------------------
ns.UI.MainWindow:Toggle()
check(ns.UI.MainWindow:IsShown(), "main window opens")
for _, tab in ipairs(ns.UI.Tabs) do
  ns.UI.MainWindow:Select(tab.id)
  ns.UI.MainWindow:Refresh()
  check(tab.frame ~= nil, "tab built: " .. tab.id)
  -- exercise sorting on every column and the first row's tooltip
  for _, col in ipairs(tab.table.columns) do
    tab.table.sortKey = col.key
    tab.table:Rebuild()
  end
  for _, rf in ipairs(tab.table.rowFrames) do
    if rf.row and not rf.row.isHeader and rf.row.onEnter then rf.row.onEnter(rf, rf.row); break end
  end
  -- collapse a group
  for _, rf in ipairs(tab.table.rowFrames) do
    if rf.row and rf.row.isHeader then M.Click(rf); break end
  end
end
local writsTab = ns.UI.Tabs[1]
writsTab.state.group = "rep"; writsTab.state.rep = 125; writsTab:Refresh()
writsTab.state.group = "prof"; writsTab.state.rep = nil; writsTab.state.zone = "continent:Kalimdor"; writsTab:Refresh()
writsTab.state.group = "none"; writsTab:Refresh()
writsTab.state.group = "zone"; writsTab.state.zone = nil; writsTab:Refresh()

-- minimap tooltip and addon compartment
ns.UI.MinimapButton:FillTooltip(GameTooltip)
local hasRep = false
for _, line in ipairs(GameTooltip.lines) do if line:find("rep", 1, true) then hasRep = true end end
check(hasRep, "minimap tooltip shows reputation")
VlaskyCommerce_OnAddonCompartmentEnter(nil, UIParent)
VlaskyCommerce_OnAddonCompartmentClick(nil, "LeftButton")

-- auction house tabs, integrated into a Blizzard-like AH frame
local ahf = CreateFrame("Frame", "AuctionHouseFrame", UIParent)
ahf.Tabs = { CreateFrame("Button", "AHTab1", ahf), CreateFrame("Button", "AHTab2", ahf), CreateFrame("Button", "AHTab3", ahf) }
M.FireEvent("AUCTION_HOUSE_SHOW")
M.Advance(0.5)
local tab1 = _G.VlaskyCommerceAHTab1
check(tab1 ~= nil, "AH tab created")
M.Click(tab1)
M.Advance(0.5)
M.Click(_G.VlaskyCommerceAHTab2)
M.Advance(0.5)
M.Click(ahf.Tabs[1]) -- a Blizzard tab hides our panels
M.Advance(0.5)

-- slash commands
for _, cmd in ipairs({ "writs", "rep", "prices", "help", "minimap", "minimap" }) do SlashCmdList.VLASKYCOMMERCE(cmd) end
SlashCmdList.VLASKYCOMMERCE("validate")
M.Advance(12)

print(("ALL TESTS PASSED: %d checks"):format(passed))
