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
VlaskyCommerceDB = { prices = { ["-" .. SIDE] = { [1] = { t = 1, total = 0, src = "old" } } }, lastFullScan = { ["-" .. SIDE] = 1 } }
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
check(ns.U.HouseKey() == "Forever-" .. SIDE, "empty realm name falls back to Forever (" .. ns.U.HouseKey() .. ")")
check(ns.db.prices["Forever-" .. SIDE][1] and ns.db.prices["-" .. SIDE] == nil, "0.1.0 prices moved to the new key")
check(ns.db.lastFullScan["Forever-" .. SIDE] == 1 and ns.db.lastFullScan["-" .. SIDE] == nil, "0.1.0 scan time moved")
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
section("writs delivered before the addon saw them")
---------------------------------------------------------------------------
local hg, rlh, wrong = ns.Writs:Get(264040), ns.Writs:Get(264146), ns.Writs:Get(264041)
check(hg.questID == 94240 and hg.questVerified, "quest ID derived from the item ID and confirmed by title")
check(rlh.questID == 94346 and rlh.questVerified and M.questRequests >= 1, "uncached quest title requested, then confirmed")
check(wrong.questID == nil, "a derived quest ID whose title doesn't match is dropped")
check(ns.Writs:Get(264160).questID == 94360 and ns.Writs:Get(264011).questID == 94211, "every writ gets a quest ID")
check(not ns.Writs:IsDoneToday(hg), "not delivered yet")
M.completed[94240] = true -- turned in earlier today, before the addon was installed
check(ns.Writs:IsDoneToday(hg), "a writ delivered before install shows as delivered today")
local s2 = ns.Writs:Summary()
check(s2.doneToday == 1, "counted in today's summary (" .. s2.doneToday .. ")")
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
check(ns.Items:GetID("Potion of Demonslaying") == nil, "candidate rejected when the client names the item differently")
check(ns.Items:GetID("Waylaid Crate: Artisan Ingots") == 248712, "crate ID found by reading Forever's item ID range")
check(InLog("item ID candidates:") and InLog("item ID scan:"), "both ID searches logged")
check(ns.db.itemScan ~= nil, "the ID range is read once per client build")
M.questLog = { { questID = 94276, mapID = 1434 } } -- the Wicked Mithril Blade writ is in the quest log
M.FireEvent("QUEST_ACCEPTED", 94276)
M.Advance(2)
check(ns.Writs:Get(264076).zone == "Stranglethorn Vale", "turn-in zone learned from the quest's map marker")
check(ns.db.writs[264076].zone == "Stranglethorn Vale", "and saved")
M.questLog = {}
local cvq = ns.UI.CrateView
local ingots, ore
for _, c in ipairs(ns.Data.Crates) do
  if c.short == "Artisan Ingots" then ingots = c end
  if c.kind == "gathered" and not ns.Items:GetID(c.name) and not ore then ore = c end
end
check(cvq.Quality(ingots) == 2, "crate quality from the item")
check(cvq.Quality(ore) == 1, "gathered-goods crate without an ID counts as white")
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
-- hovering the crafted item's cell shows that item's plain tooltip; the order name shows ours
local wt1 = ns.UI.Tabs[1]
wt1.state.search = "Troll's Blood"
wt1:Refresh()
M.Advance(0)
local hrf = writsTable.rowFrames[2]
check(hrf.row and hrf.row.items and hrf.row.items.have == 90001, "the item cell knows its item")
local function CursorOn(rf, key)
  for i, col in ipairs(writsTable.columns) do
    if col.key == key then M.cursorX = rf:GetLeft() + writsTable.colX[i].x + writsTable.colX[i].w / 2 end
  end
end
CursorOn(hrf, "have")
M.Script(hrf, "OnEnter")
local plain = table.concat(GameTooltip.lines, "\n")
check(GameTooltip.lines[1] == "Lesser Troll's Blood Elixir" and not plain:find("Vlasky Commerce", 1, true) and not plain:find("Rewards", 1, true), "item cell: plain item tooltip")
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
          if line:find("Vlasky Commerce", 1, true) then own = own + 1 end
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
check(ns.UI.Tabs[2].table.flat[1].title:find("Favor", 1, true), "crate group header shows the Favor and cost total")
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
local otherView = CreateFrame("Frame", "TestAHOtherView", ahf)
otherView:SetAllPoints(ahf)
otherView:SetFrameLevel(500)

M.FireEvent("AUCTION_HOUSE_SHOW")
M.Advance(1)
local side1, side2 = _G.VlaskyCommerceAHTab1, _G.VlaskyCommerceAHTab2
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

-- buy dialog --------------------------------------------------------------------
M.searchResults[264017] = { commodity = false, list = { { 12000, 1 }, { 13000, 1 } } }
M.searchResults[90001] = { commodity = false, list = { { 2100, 1 }, { 2600, 1 } } }
M.searchResults[765] = { commodity = true, list = { { 18, 50 }, { 22, 100 } } }
M.searchResults[248680] = { commodity = false, list = { { 500, 1 } } }
M.SetBag(0, {})
M.FireEvent("BAG_UPDATE_DELAYED")
M.Advance(1)
local BD = AT.BuyDialog
local D
BD:Open("writ", ns.Writs:Get(264017))
D = _G.VlaskyCommerceBuyDialog
M.Advance(6)
check(BD:IsShown() and BD.parts.writ and BD.parts.item and not BD.parts.recipe, "dialog lists the writ and the item (recipe known)")
check(BD:Quote(BD.parts.writ) == 12000 and BD:Quote(BD.parts.item) == 2100, "prices searched again for the dialog")
local bought0 = #M.purchases
M.Click(D.buyA)
check(ns.Buy.state == "confirm" and #M.purchases == bought0, "buying an item listing waits for Confirm; nothing bought yet")
M.Click(D.confirm)
check(M.CountPurchases("bid") == 1 and M.purchases[#M.purchases][2] == 264017 * 10 + 1 and M.purchases[#M.purchases][3] == 12000, "Confirm buys the cheapest listing by its auction ID")
M.Advance(1)
check(ns.Buy.state == "done" and BD.parts.writ.bought == 1 and D.buyA.__enabled == false, "bought, and its button is off")
local herbsCrate
for _, c in ipairs(ns.Data.Crates) do if c.short == "Apprentice Herbs" then herbsCrate = c end end
BD:Open("crate", herbsCrate)
M.Advance(8)
check(BD.parts.crate and BD.parts.bundle and BD.parts.bundle.itemID == 765 and BD:Quote(BD.parts.bundle) == 360, "crate dialog: the crate and the cheapest bundle, freshly priced")
M.Click(D.buyB)
check(ns.Buy.state == "quoting" and M.CountPurchases("start") == 1, "a commodity purchase asks the AH for a quote")
M.Advance(1)
check(ns.Buy.state == "confirm" and ns.Buy.price == 360 and D.confirm:IsShown(), "the quote waits for Confirm")
M.Click(D.confirm)
M.Advance(1)
check(M.CountPurchases("confirm") == 1 and ns.Buy.state == "done", "confirmed and bought")
M.quoteFactor = 3
BD:Open("crate", herbsCrate)
M.Advance(8)
M.Click(D.buyB)
M.Advance(1)
check(ns.Buy.state == "failed" and M.CountPurchases("cancel") >= 1 and M.CountPurchases("confirm") == 1, "a quote far above the search is refused and cancelled")
M.quoteFactor = 1
BD:Open("crate", herbsCrate)
M.Advance(8)
M.Click(D.buyAll)
check(ns.Buy.state == "confirm", "Buy all starts with the first part")
M.Click(D.confirm)
M.Advance(1)
check(BD.queue and #BD.queue == 1 and D.buyAll:GetText():find("Buy next", 1, true), "then the next part waits for its own click")
M.Click(D.buyAll)
M.Advance(1)
check(ns.Buy.state == "confirm", "next part quoted")
M.Click(D.confirm)
M.Advance(1)
check(ns.Buy.state == "done" and BD.queue == nil, "Buy all done")
BD:Close()
check(not D:IsShown(), "dialog closes")
local function LogHas(text)
  for _, line in ipairs(ns.db.log) do if line:find(text, 1, true) then return true end end
  return false
end
check(LogHas("other tab TestAHOther1 'Shopping'") and LogHas("our tab VlaskyCommerceAHTab1"), "AH layout written to the log")

-- slash commands
for _, cmd in ipairs({ "writs", "rep", "prices", "help", "minimap", "minimap" }) do SlashCmdList.VLASKYCOMMERCE(cmd) end
SlashCmdList.VLASKYCOMMERCE("validate")
M.Advance(12)

---------------------------------------------------------------------------
section("item tooltips")
---------------------------------------------------------------------------
local function Hover(id) return table.concat(M.HoverItem(id), "\n") end
local wt = Hover(264017)
check(wt:find("Vlasky Commerce", 1, true), "writ item tooltip has our section")
check(wt:find("Rewards", 1, true) and wt:find("+75", 1, true), "writ tooltip: reputation")
check(wt:find("Cost to finish  (AH ", 1, true), "writ tooltip: cost with the price age")
check(wt:find("Writ |", 1, true) and wt:find("each)", 1, true), "writ tooltip: writ and crafted item priced, per unit")
check(wt:find("Recipe |", 1, true) and wt:find("known", 1, true), "writ tooltip: recipe known")
check(wt:find("Rep per gold", 1, true), "writ tooltip: rep per gold")
M.SetBag(0, {
  [1] = { itemID = 248680, count = 1, tooltip = { "Silverleaf: 12/20" } },
  [2] = { itemID = 765, count = 3 },
  [3] = { itemID = 248700, count = 1 },
  [4] = { itemID = 248549, count = 1 },
})
M.FireEvent("BAG_UPDATE_DELAYED")
M.Advance(1)
local ct = Hover(248680)
check(ct:find("Fill with ONE bundle", 1, true), "crate tooltip lists the bundles")
check(ct:find("15/20", 1, true) and ct:find("each)", 1, true), "partial bundle: have/need and the missing part priced per unit")
check(ct:find("Cheapest to finish", 1, true) and ct:find("Per Favor", 1, true), "crate tooltip: cheapest to finish and per Favor")
check(Hover(248700):find("Sealed and ready", 1, true), "sealed crate tooltip says where to hand it in")
check(Hover(248549):find("Read the label", 1, true), "unread crate tooltip")
check(not Hover(765):find("Vlasky Commerce", 1, true), "other items' tooltips untouched")

---------------------------------------------------------------------------
section("log")
---------------------------------------------------------------------------
check(LogHas("===== session start: Vlasky Commerce") and LogHas("character Vlasky Horezu") and LogHas("addons loaded: VlaskyCommerce"), "session header")
check(LogHas("AH tabs set up on AuctionHouseFrame (right-side tabs)"), "AH setup logged")
check(LogHas("[AH] full scan:") and LogHas("Full scan done"), "full scan logged")
check(LogHas("vendor scan: " .. FACTION.vendors.Alchemy), "vendor scan logged")
check(LogHas("turned in Lesser Troll's Blood Elixir"), "turn-in logged")
check(LogHas("quest 94241 is 'Some Other Quest'") and LogHas("writ quest IDs: "), "quest ID check logged")
check(LogHas("writs delivered today:"), "today's writs logged")
local ran = false
ns:Subscribe("TEST_MESSAGE", function() error("boom") end)
ns:Subscribe("TEST_MESSAGE", function() ran = true end)
local errorsBefore = #M.errors
ns:Fire("TEST_MESSAGE")
check(ran, "a failing handler doesn't stop the next one")
check(LogHas("[E] TEST_MESSAGE:") and LogHas("boom"), "error written to the log")
check(#M.errors == errorsBefore + 1, "error still passed on to the error handler (BugSack)")
M.Script(_G.VlaskyCommerceMinimapButton, "OnClick", "LeftButton") -- errors in UI scripts are caught too
ns:Print("|cff40ff40green|r text")
check(LogHas("[I] green text"), "chat output logged without colour codes")
SlashCmdList.VLASKYCOMMERCE("diag")
check(LogHas("----- diagnostics -----") and LogHas("table 'writs': visible=") and LogHas("supply faction: " .. SIDE), "diagnostics written")
check(LogHas("AH window AuctionHouseFrame"), "diagnostics include the AH layout")
SlashCmdList.VLASKYCOMMERCE("save")
check(M.reloads == 1, "/vcomm save reloads the UI so WoW writes the log")
for i = 1, 3500 do ns:Log("D", "filler", i) end
check(#ns.db.log <= 3200 and LogHas("filler 3500") and not LogHas("filler 1 "), "log stays bounded, newest kept")

-- errors inside handlers are caught and logged (as in game), so check none slipped by
local unexpected = {}
for _, e in ipairs(M.errors) do
  if not e:find("boom", 1, true) then unexpected[#unexpected + 1] = e end
end
check(#unexpected == 0, "no unexpected Lua errors:\n" .. table.concat(unexpected, "\n"))

print(("ALL TESTS PASSED: %d checks"):format(passed))
