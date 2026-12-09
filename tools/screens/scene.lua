-- A believable play session for the page screenshots: an Alliance crafter at Honored, a full AH
-- scan, writs and crates in the bags, a few writs done (each order once per character, since the
-- hotfixes of December 8, 2026), the supply quests under way, recipes read.
-- Prices are made up (seeded), in the range the WoW: Forever AH showed in November 2026.
local M, ns = __mock, __ns
local U = ns.U

local seed = 20261127
local function Rand() -- small LCG: the same numbers on every run
  seed = (seed * 1103515245 + 12345) % 2147483648
  return seed / 2147483648
end
local function Between(a, b) return math.floor(a + (b - a) * Rand() + 0.5) end

ns.version = ns.BUILD -- the mock reports a test version
local SIDE = M.faction
local FID = SIDE == "Alliance" and 2586 or 2587
local FACTION = ns.Data.Factions[SIDE]
M.factions[FID] = { name = FACTION.name, reaction = 6, currentReactionThreshold = 9000, nextReactionThreshold = 21000, currentStanding = 14840 }
M.favor = 245
M.money = 4831250
M.resetIn = 5 * 3600 + 12 * 60

---------------------------------------------------------------------------
-- items the client knows (names, quality)
---------------------------------------------------------------------------
local GEAR = { "Boots", "Gloves", "Helm", "Hood", "Belt", "Pants", "Leggings", "Shoulders", "Vest", "Robe",
  "Cloak", "Bracers", "Sash", "Gown", "Tunic", "Shirt", "Headband", "Breastplate", "Gauntlets", "Mantle",
  "Spaulders", "Dagger", "Sword", "Axe", "Mace", "Hammer", "Spyglass", "Overalls", "Cap", "Girdle", "Bracer" }
local function IsGear(name)
  for _, k in ipairs(GEAR) do if name:find(k, 1, true) then return true end end
  return false
end
local function Add(id, name, quality)
  if not id or not name then return end
  M.AddItem(id, name)
  M.items[id].quality = quality or 1
  if IsGear(name) then M.items[id].gear, M.items[id].classID = true, 4 end
end

M.FireEvent("ADDON_LOADED", "HCraft")
M.FireEvent("PLAYER_LOGIN")
M.Advance(45)

local writs = ns.Writs:All()
for _, w in ipairs(writs) do
  Add(w.itemID, ns.Data.WRIT_PREFIX .. w.name, 1)
  Add(ns.Items:GetID(w.name), w.name, IsGear(w.name) and 2 or 1)
end
local crateIDs = {}
for _, c in ipairs(ns.Data.Crates) do
  local id = ns.Items:GetID(c.name)
  crateIDs[c] = id
  Add(id, c.name, c.favor >= 15 and 2 or 1)
  for _, o in ipairs(c.options) do Add(ns.Items:GetID(o.name), o.name, 1) end
end
Add(248549, "Waylaid Crate", 1)
Add(9248702, "Sealed Waylaid Crate: Apprentice Ore", 1)
Add(262888, "Sealed Journeyman's Writ", 1)
Add(2996, "Bolt of Linen Cloth", 1)
Add(2320, "Coarse Thread", 1)
Add(2321, "Fine Thread", 1)
Add(4306, "Silk Cloth", 1)
Add(2604, "Red Dye", 1)


-- reputation earned today: two Journeyman turn-ins' worth (the two writs Bags() marks handed in today)
M.factions[FID].currentStanding = 15015
M.FireEvent("UPDATE_FACTION")
M.Advance(1)
M.factions[FID].currentStanding = 15190
M.FireEvent("UPDATE_FACTION")
M.Advance(1)

-- the one-time supply quests: the Shipping Label done, You're Hired! in the log with 2 of 3 crates
-- (a made-up quest ID: HCraft knows the quest by its Sealed Journeyman's Writ reward)
M.completed[FACTION.labelQuest] = true
M.questLog = { { questID = 98301, title = "You're Hired!", rewards = { 262888 }, objectives = { { 2, 3 } } } }
M.FireEvent("QUEST_ACCEPTED", 98301)
M.Advance(11)

-- recipes: their items, and what each makes (made-up item IDs; the client would give real ones)
local RI = ns.RecipeInfo
local recipeItems = {}
for _, prof in ipairs(ns.Data.PROFESSIONS) do
  for _, r in ipairs(ns.Vendor:GetRecipes(prof, true)) do
    if r.itemID then
      Add(r.itemID, r.fullName or r.name, (r.cost or 0) >= 60 and 2 or 1)
      recipeItems[#recipeItems + 1] = r
      local made, cname, enchant = RI:Created(prof, r.name)
      if not made and cname and not enchant then
        local fake = 9000000 + r.itemID
        Add(fake, cname, IsGear(cname) and 2 or 1)
        ns.Items:Learn(cname, fake, "scene")
      end
    end
  end
end
-- Silky Boots: its built-in recipe details (made item and reagents) and those items' names
Add(253891, "Silky Boots", 2)
Add(2997, "Bolt of Woolen Cloth", 1)
Add(249409, "Cerulean Dye", 1)
Add(3182, "Spider's Silk", 1)
M.Advance(1)
for i, r in ipairs(ns.Vendor:GetRecipes("Tailoring", true)) do
  if i % 7 == 2 then ns.Vendor:SetKnown(r.itemID, "Tailoring", r.name) end
end

---------------------------------------------------------------------------
-- the auction house (a full scan)
---------------------------------------------------------------------------
local TIER_WRIT = { J = { 900, 2800 }, E = { 3500, 12000 }, A = { 18000, 55000 } }
local TIER_ITEM = { J = { 800, 6000 }, E = { 4000, 25000 }, A = { 15000, 120000 } }
local CRATE_MATS = { { 8, 35 }, { 20, 90 }, { 60, 250 }, { 150, 600 } }
M.auctions = {}
local function List(id, name, count, unit)
  if not id then return end
  M.auctions[#M.auctions + 1] = { name = name, count = count, buyout = unit * count, itemID = id }
end
for _, w in ipairs(writs) do
  local p = Between(TIER_WRIT[w.tier][1], TIER_WRIT[w.tier][2])
  for k = 0, 2 do List(w.itemID, ns.Data.WRIT_PREFIX .. w.name, 1, p + k * 15) end -- item auctions hold one writ each
  local item = ns.Items:GetID(w.name)
  local ip = Between(TIER_ITEM[w.tier][1], TIER_ITEM[w.tier][2])
  if IsGear(w.name) then List(item, w.name, 1, ip) else List(item, w.name, 5, math.floor(ip / 3)) end
end
for _, c in ipairs(ns.Data.Crates) do
  List(crateIDs[c], c.name, 1, Between(600, 4500))
  local r = CRATE_MATS[c.tier] or CRATE_MATS[1]
  for _, o in ipairs(c.options) do List(ns.Items:GetID(o.name), o.name, 20, Between(r[1], r[2])) end
end
List(2996, "Bolt of Linen Cloth", 20, 38)
List(2320, "Coarse Thread", 20, 9)
List(2321, "Fine Thread", 20, 31)
List(2997, "Bolt of Woolen Cloth", 20, 52)
List(249409, "Cerulean Dye", 20, 73)
List(3182, "Spider's Silk", 5, 410)
List(4306, "Silk Cloth", 20, 64)
List(2604, "Red Dye", 20, 47)
for _, r in ipairs(recipeItems) do List(r.itemID, r.fullName or r.name, 1, Between(2500, 30000)) end

-- the AH window (the client's frame isn't in the mock: a plain one with Blizzard's three tabs)
local ahf = CreateFrame("Frame", "AuctionHouseFrame", UIParent)
ahf:SetSize(800, 538)
ahf:SetPoint("TOPLEFT", UIParent, "TOPLEFT", 40, -60)
ahf:SetFrameStrata("HIGH")
ahf.Tabs = {}
for i, label in ipairs({ "Buy", "Sell", "Auctions" }) do
  local t = CreateFrame("Button", "AuctionHouseFrameTab" .. i, ahf)
  t:SetSize(84, 28)
  if i == 1 then t:SetPoint("TOPLEFT", ahf, "BOTTOMLEFT", 16, 2) else t:SetPoint("LEFT", ahf.Tabs[i - 1], "RIGHT", 2, 0) end
  t:SetText(label)
  ahf.Tabs[i] = t
end
do -- a plain look for the AH window: background, title, tab buttons
  local bg = ahf:CreateTexture(nil, "BACKGROUND")
  bg:SetAllPoints()
  bg:SetColorTexture(0.09, 0.08, 0.07, 1)
  local top = ahf:CreateTexture(nil, "BORDER")
  top:SetPoint("TOPLEFT"); top:SetPoint("TOPRIGHT"); top:SetHeight(24)
  top:SetColorTexture(0.16, 0.13, 0.08, 1)
  local edge = { { "TOPLEFT", "TOPRIGHT", nil, 2 }, { "BOTTOMLEFT", "BOTTOMRIGHT", nil, 2 }, { "TOPLEFT", "BOTTOMLEFT", 2 }, { "TOPRIGHT", "BOTTOMRIGHT", 2 } }
  for _, e in ipairs(edge) do
    local t = ahf:CreateTexture(nil, "BORDER")
    t:SetPoint(e[1]); t:SetPoint(e[2])
    if e[3] then t:SetWidth(e[3]) else t:SetHeight(e[4]) end
    t:SetColorTexture(0.45, 0.38, 0.22, 1)
  end
  local title = ahf:CreateFontString(nil, "OVERLAY", "GameFontNormal")
  title:SetPoint("TOP", 0, -6)
  title:SetText("Auction House")
  for _, tab in ipairs(ahf.Tabs) do
    local tb = tab:CreateTexture(nil, "BACKGROUND")
    tb:SetAllPoints()
    tb:SetColorTexture(0.14, 0.11, 0.07, 1)
    local fs = tab:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    fs:SetPoint("CENTER")
    tab:SetFontString(fs)
    tab:SetText(tab:GetText())
  end
end
function ahf:SetDisplayMode() end
function ahf:GetDisplayMode() return "Buy" end
ahf:Hide()

ns.db.window.ahWritsFilter = { group = "none" } -- one list, best rep per gold first
ns.db.window.recipesFilter = { prof = "Tailoring", group = "skill" }
M.FireEvent("AUCTION_HOUSE_SHOW")
ahf:Show()
M.Advance(0.2)
assert(ns.AH:StartFullScan())
M.Advance(5)

-- some prices are a few hours old, one is from yesterday
do
  local house = ns.db.prices[U.HouseKey()]
  local n = 0
  for id, p in pairs(house) do
    n = n + 1
    if type(p) == "table" and p.t then
      if n % 9 == 0 then p.t = p.t - 3 * 3600 - Between(0, 3600) end
      if n % 47 == 0 then p.t = p.t - 27 * 3600 end
    end
  end
end
M.FireEvent("AUCTION_HOUSE_CLOSED")
ahf:Hide()
M.Advance(1)

---------------------------------------------------------------------------
-- bags, writs done
---------------------------------------------------------------------------
__scene = { ahf = ahf }
function __scene.Bags(readyWrit, waitingWrit, doneWrits, herbs, fabrics)
  for _, id in ipairs(doneWrits) do
    local w = ns.Writs:Get(id)
    if w and w.questID then M.completed[w.questID] = true end
  end
  local ready = ns.Writs:Get(readyWrit)
  local waiting = ns.Writs:Get(waitingWrit)
  M.completed[waiting.questID] = true
  -- today's two turn-ins: this copy's order, and the first done writ
  ns.char.turnins[waiting.itemID] = U.Now() - 3600
  if doneWrits[1] then ns.char.turnins[doneWrits[1]] = U.Now() - 5400 end
  M.SetBag(0, {
    [1] = { itemID = ready.itemID, count = 1, questID = ready.questID },
    [2] = { itemID = ns.Items:GetID(ready.name), count = ready.qty or 1 },
    [3] = { itemID = waiting.itemID, count = 1, questID = waiting.questID },
    [4] = { itemID = crateIDs[herbs], count = 1, tooltip = { herbs.options[2].name .. ": 12/" .. herbs.options[2].qty } },
    [5] = { itemID = ns.Items:GetID(herbs.options[2].name), count = 4 },
    [6] = { itemID = crateIDs[fabrics], count = 1 },
    [7] = { itemID = ns.Items:GetID(fabrics.options[1].name), count = 10 },
    [8] = { itemID = 262888, count = 2 },
    [9] = { itemID = 9248702, count = 1 },
  })
  M.SetBag(1, {
    [1] = { itemID = 2996, count = 1 },
    [2] = { itemID = 2320, count = 4 },
  })
  M.FireEvent("QUEST_TURNED_IN")
  M.FireEvent("BAG_UPDATE_DELAYED")
  M.Advance(2)
end
__scene.crateIDs = crateIDs
