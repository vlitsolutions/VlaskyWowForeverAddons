-- Price memory per auction house. A record keeps the cheapest listings as a price ladder so the
-- cost of N units can be worked out the way the AH sells commodities (cheapest units first).
-- Prices are a snapshot: listings sell or change, so every value carries its scan time.
local _, ns = ...
local U = ns.U

local Pricing = {}
ns.Pricing = Pricing

local MAX_LADDER_UNITS = 2000 -- enough for any bundle or writ (e.g. 200 Crafted Solid Shot)
local STALE_AFTER = 2 * 3600
local OLD_AFTER = 24 * 3600

local function House()
  local key = U.HouseKey()
  local prices = ns.db.prices[key]
  if not prices then
    prices = {}
    ns.db.prices[key] = prices
  end
  return prices, key
end

-- listings: array of { unit = copper per item, qty = n }. Bid-only listings must be filtered out.
function Pricing:Store(itemID, listings, source)
  if not itemID then return end
  table.sort(listings, function(a, b) return a.unit < b.unit end)
  local ladder, units, total = {}, 0, 0
  for _, l in ipairs(listings) do
    total = total + l.qty
    if units < MAX_LADDER_UNITS then
      local n = #ladder
      if n > 0 and ladder[n - 1] == l.unit then
        ladder[n] = ladder[n] + l.qty -- merge equal prices
      else
        ladder[n + 1] = l.unit
        ladder[n + 2] = l.qty
      end
      units = units + l.qty
    end
  end
  local prices = House()
  if #ladder == 0 then
    prices[itemID] = { t = U.Now(), src = source, total = 0 } -- seen as "none listed"
  else
    prices[itemID] = { t = U.Now(), src = source, total = total, min = ladder[1], ladder = ladder }
  end
end

function Pricing:Get(itemID)
  if not itemID or not ns.db then return nil end
  return (House())[itemID]
end

-- Cost to buy qty units: copper, enough (false if fewer were listed), scan time.
-- Returns nil if the item was never priced.
function Pricing:Cost(itemID, qty)
  local rec = self:Get(itemID)
  if not rec then return nil end
  qty = qty or 1
  if not rec.ladder then return nil, false, rec.t end
  local left, cost, i = qty, 0, 1
  local ladder = rec.ladder
  while left > 0 and i < #ladder do
    local take = math.min(left, ladder[i + 1])
    cost = cost + take * ladder[i]
    left = left - take
    i = i + 2
  end
  if left > 0 then
    -- not enough in the ladder; if the AH had more than we kept, extrapolate at the last price
    if rec.total and rec.total >= qty then
      cost = cost + left * ladder[#ladder - 1]
      return cost, true, rec.t
    end
    return cost, false, rec.t
  end
  return cost, true, rec.t
end

-- "fresh" | "stale" | "old" | nil
function Pricing:Freshness(t)
  if not t then return nil end
  local age = U.Now() - t
  if age > OLD_AFTER then return "old" end
  if age > STALE_AFTER then return "stale" end
  return "fresh"
end

-- Money text coloured by age; "?" if unknown, "none" if not listed.
function Pricing:Format(copper, t, enough)
  if copper == nil then
    if t then return U.Color(U.COLOR.dim, "none listed") end
    return U.Color(U.COLOR.dim, "?")
  end
  local text = U.Money(copper)
  local fresh = self:Freshness(t)
  if enough == false then text = text .. U.Color(U.COLOR.red, "*") end
  if fresh == "old" then return U.Color(U.COLOR.red, text) end
  if fresh == "stale" then return U.Color(U.COLOR.gray, text) end
  return U.Color(U.COLOR.white, text)
end

-- What a writ still costs you on the AH:
--   writ   - the writ itself, if you don't carry one (setting: includeWritCost)
--   item   - the crafted item(s) you're missing
--   recipe - the recipe, if this character doesn't know it (setting: includeRecipeCost)
function Pricing:WritCost(writ)
  local settings = ns.db.settings
  local out = {}
  local function Use(t)
    if t and (not out.oldest or t < out.oldest) then out.oldest = t end
  end
  out.carried = ns.Inventory:GetWritCount(writ.itemID) > 0
  out.writPrice, out.writEnough, out.writAge = self:Cost(writ.itemID, 1)

  local qty = writ.qty or 1
  local itemID = writ.name and ns.Items:GetID(writ.name)
  out.itemID = itemID
  out.have = itemID and ns.Inventory:Count(itemID) or 0
  out.missingQty = math.max(0, qty - out.have)
  if itemID then
    out.itemPrice, out.itemEnough, out.itemAge = self:Cost(itemID, qty)
    if out.missingQty > 0 then out.itemMissing = self:Cost(itemID, out.missingQty) else out.itemMissing = 0 end
  end

  local prefix = writ.prof and ns.Data.RECIPE_PREFIX[writ.prof]
  local recipeID = prefix and writ.name and ns.Items:GetID(prefix .. writ.name)
  out.recipeID = recipeID
  out.recipeKnown = recipeID and ns.Vendor:IsRecipeKnown(recipeID) or false
  if recipeID then out.recipePrice, out.recipeEnough, out.recipeAge = self:Cost(recipeID, 1) end

  local total, complete = 0, true
  if not out.carried and settings.includeWritCost then
    if out.writPrice then total = total + out.writPrice; Use(out.writAge) else complete = false end
  end
  if out.missingQty > 0 then
    if out.itemMissing then total = total + out.itemMissing; Use(out.itemAge) else complete = false end
  end
  if settings.includeRecipeCost and recipeID and not out.recipeKnown and out.recipePrice then
    total = total + out.recipePrice
    Use(out.recipeAge)
  end
  out.total, out.complete = total, complete
  local rep = ns.Writs:GetRep(writ)
  if rep and total > 0 then out.repPerGold = rep / (total / 10000) end
  return out
end

function Pricing:LastFullScan()
  if not ns.db then return nil end
  return ns.db.lastFullScan[U.HouseKey()]
end

function Pricing:Count()
  if not ns.db then return 0 end
  return U.Count(House())
end

ns:AddCommand("prices", "show how many prices are stored for this auction house", function()
  local _, key = House()
  ns:Print(("%d prices for %s, last full scan %s."):format(Pricing:Count(), key, U.Ago(Pricing:LastFullScan())))
end)
