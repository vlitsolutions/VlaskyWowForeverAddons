-- Other client languages, run by run_tests.py once per translated locale: the interface is
-- translated, game data is matched by ID, and the names a player reads come from the client.
-- In this mock the client's name for something is "<locale> <English name>".
local M, ns = __mock, __ns
local passed = 0
local LOC = M.locale

local function check(cond, msg)
  if not cond then error("FAIL [" .. tostring(LOC) .. "]: " .. msg, 2) end
  passed = passed + 1
end

local function Loc(name) return LOC .. " " .. name end
local L = ns.L

---------------------------------------------------------------------------
-- the client, in another language
---------------------------------------------------------------------------
local SIDE = M.faction
local FID = SIDE == "Alliance" and 2586 or 2587
M.factions[FID] = { name = Loc("supply faction"), reaction = 6, currentReactionThreshold = 9000, nextReactionThreshold = 21000, currentStanding = 12000 }
_G.FACTION_STANDING_LABEL6 = Loc("Honored")
local getCurrency = C_CurrencyInfo.GetCurrencyInfo
C_CurrencyInfo.GetCurrencyInfo = function(id)
  local info = getCurrency(id)
  if info then info.name = Loc("Merchant's Favor") end
  return info
end

M.FireEvent("ADDON_LOADED", "HCraft")
M.FireEvent("PLAYER_LOGIN")
M.Advance(3)

check(ns.locale == LOC and not ns.isEnglish, "the client's language is known")
check(L["Full scan"] ~= "Full scan" and L["Recipes"] ~= "Recipes", "the interface is translated")
check(L["a key nobody translated"] == "a key nobody translated", "a missing translation falls back to English")
check(ns.db.factionIDs[SIDE] == FID, "the supply faction is found by its ID, whatever its name")
check(ns.Reputation:FactionName() == Loc("supply faction"), "the faction is shown with the client's name")
check(ns.U.StandingLabel("Honored") == Loc("Honored"), "standings use the client's words")
check(ns.Reputation:FavorName() == Loc("Merchant's Favor"), "the currency is shown with the client's name")

---------------------------------------------------------------------------
-- names come from the client, matching stays on IDs
---------------------------------------------------------------------------
local writ
for _, w in ipairs(ns.Writs:All()) do
  if not writ and w.name and ns.Items:GetID(w.name) then writ = w end
end
local craftedID = ns.Items:GetID(writ.name)
M.AddItem(craftedID, Loc(writ.name))
check(ns.UI.WritView.Name(writ):find(Loc(writ.name), 1, true), "a writ shows its crafted item's name from the client")
-- a name the client hasn't loaded yet: English until it arrives, then the window redraws
local lateID = 2589
M.AddItem(lateID, Loc("Linen Cloth"), false)
local redrawn = false
ns:Subscribe("ITEM_NAMES_LOADED", function() redrawn = true end)
check(ns.U.LocalItemName(lateID, "Linen Cloth") == "Linen Cloth", "English until the client has the name")
M.Advance(1)
check(redrawn and ns.U.LocalItemName(lateID, "Linen Cloth") == Loc("Linen Cloth"), "the name arrives and the windows are told")

local crate
for _, c in ipairs(ns.Data.Crates) do if c.short == "Expert Ore" then crate = c end end
local crateID = ns.Items:GetID(crate.name)
check(crateID == 248692, "the crate's ID is built in")
M.AddItem(crateID, Loc("crate") .. ": " .. Loc("Expert Ore"))
check(ns.UI.CrateView.ShortName(crate) == Loc("Expert Ore"), "a crate shows the client's name after its colon")
M.SetBag(0, { { itemID = crateID, count = 2 } })
M.FireEvent("BAG_UPDATE_DELAYED")
M.Advance(3)
local state = ns.Inventory:GetCrateState(crate.key)
check(state and state.unfilled == 2, "crates in bags are found by item ID")

-- the profession window, read by recipe spell ID (its recipe names are in the client's language)
local sbSpell = 1257371
local sb = ns.RecipeInfo:Get("Tailoring", "Silky Boots")
check(sb and sb.spellID == sbSpell, "the built-in recipe data has the spell ID")
M.spells[sbSpell] = Loc("Silky Boots")
M.tradeProfession = Loc("Tailoring")
M.tradeRecipes[sbSpell] = { name = Loc("Silky Boots"), learned = true }
M.schematics[sbSpell] = { name = Loc("Silky Boots"), outputItemID = 253891, quantityMin = 1, reagents = { { 2997, 8 }, { 2321, 2 }, { 249409, 2 }, { 3182, 1 } } }
M.FireEvent("TRADE_SKILL_SHOW")
M.Advance(3)
check(ns.Vendor:IsRecipeKnown(253892, "Tailoring", "Silky Boots"), "a recipe learned in the profession window is matched by spell ID")

-- writ zones: the client's name for the map, by its map ID (the built-in names are English)
M.maps[1434] = Loc("Stranglethorn Vale")
check(ns.Writs:ZoneText("Stranglethorn Vale") == Loc("Stranglethorn Vale"), "a writ zone in the client's language, by its map ID")
check(ns.Writs:ZoneText("Riverglades") == "Riverglades", "a zone with no known map ID stays as it is")
M.maps[1950] = { name = Loc("Riverglades"), mapType = 3, parent = 1415 }
check(ns.Writs:ZoneMapID("Riverglades") == nil, "other clients don't look zones up by their English name")

---------------------------------------------------------------------------
-- every window, tooltip and command, in this language: none may raise an error
---------------------------------------------------------------------------
ns.UI.MainWindow:Toggle()
M.Advance(0)
local rt
for _, tab in ipairs(ns.UI.Tabs) do
  ns.UI.MainWindow:Select(tab.id)
  M.Advance(0)
  check(tab.frame ~= nil, "tab built: " .. tab.id)
  local modes = tab.id == "recipes" and { "rep", "skill", "slot" } or (tab.id == "writs" and { "zone", "rep", "prof", "none" } or { false })
  for _, mode in ipairs(modes) do
    if mode then tab.state.group = mode end
    tab:Refresh()
    M.Advance(0)
    for i = 1, math.min(6, #tab.table.rowFrames) do
      local rf = tab.table.rowFrames[i]
      if rf:IsShown() and rf.row then
        M.Script(rf, "OnEnter")
        M.Script(rf, "OnLeave")
      end
    end
  end
  if tab.id == "recipes" then rt = tab end
end
rt.state.group, rt.state.prof, rt.state.search = "rep", "Tailoring", LOC:lower()
rt:Refresh()
local found
for _, r in ipairs(rt.table.flat) do
  if r.recipe and r.recipe.name == "Silky Boots" then found = r end
end
check(found and found.cells.name:find(Loc("Silky Boots"), 1, true), "recipes show the client's spell name, and the search finds it")
check(rt.summary:GetText():find(Loc("Merchant's Favor"), 1, true), "the recipe summary names the currency the client's way")
rt.state.search, rt.state.prof = nil, nil
rt:Refresh()
local wtab = ns.UI.Tabs[1]
wtab.state.group, wtab.state.search = "zone", nil
wtab:Refresh()
local stvRow, stvHeader
for _, r in ipairs(wtab.table.flat) do
  if r.writ and r.writ.zone == "Stranglethorn Vale" then stvRow = r end
  if r.isHeader and r.title and r.title:find(Loc("Stranglethorn Vale"), 1, true) then stvHeader = r end
end
check(stvRow and stvRow.cells.zone == Loc("Stranglethorn Vale") and stvHeader, "the Writs tab shows the zone in the client's language")
ns.Writs:SetWaypoint(ns.Writs:Get(264017))
check(M.waypoint and M.waypoint.uiMapID == 1434, "waypoints work on every client")

HCraft_OnAddonCompartmentEnter(nil, UIParent)
for _, cmd in ipairs({ "help", "writs", "rep", "prices", "minimap", "minimap", "log" }) do SlashCmdList.HCRAFT(cmd) end

-- the auction house tabs and the buy dialog
local ahf = CreateFrame("Frame", "AuctionHouseFrame", UIParent)
ahf:SetSize(800, 540)
ahf:SetPoint("TOPLEFT", UIParent, "TOPLEFT", 20, -100)
ahf.Tabs = {}
for i = 1, 3 do
  local t = CreateFrame("Button", "TestAHTab" .. i, ahf)
  t:SetSize(90, 32)
  if i == 1 then t:SetPoint("TOPLEFT", ahf, "BOTTOMLEFT", 20, 2) else t:SetPoint("LEFT", ahf.Tabs[i - 1], "RIGHT", -15, 0) end
  ahf.Tabs[i] = t
end
M.FireEvent("AUCTION_HOUSE_SHOW")
M.Advance(1)
for _, def in ipairs(ns.UI.AuctionTabs.defs) do
  if def.Refresh then def:Refresh() end
end
check(_G.HCraftAHTab1 ~= nil, "AH side tabs created")
M.Click(_G.HCraftAHTab1)
M.Advance(0)
M.Click(_G.HCraftAHTab2)
M.Advance(0)
ns.UI.AuctionTabs.BuyDialog:Open("writ", writ)
M.Advance(1)
ns.UI.AuctionTabs.BuyDialog:Open("crate", crate)
M.Advance(1)

local function Errors()
  local out = {}
  for _, line in ipairs(ns.db.log or {}) do
    if tostring(line):find("[E]", 1, true) then out[#out + 1] = tostring(line):sub(1, 300) end
  end
  return out
end
check(#(ns.db.log or {}) > 10, "the log is kept")
local errors = Errors()
check(#errors == 0, "no errors in the log:\n" .. table.concat(errors, "\n"))
ns.Call("locale test", function() error("on purpose") end) -- and an error would have shown up there
check(#Errors() == 1, "errors are logged")

print(("ALL TESTS PASSED: %d checks"):format(passed))
