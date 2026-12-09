-- Price memory per auction house. A record keeps the cheapest listings two ways:
--   ladder   - unit prices, cheapest units first (commodities sell per unit)
--   auctions - whole auctions { buyout, qty }, for items (writs, gear, crates), which sell per
--              auction. In Forever each item auction holds one item; the AH's item search shows
--              identical ones as one row ("x7"), and each of them is still bought on its own.
-- Prices are a snapshot: listings sell or change, so every value carries its scan time.
local _, ns = ...
local L = ns.L
local U = ns.U

local Pricing = {}
ns.Pricing = Pricing

local MAX_LADDER_UNITS = 2000 -- enough for any bundle or writ (e.g. 200 Crafted Solid Shot)
local STALE_AFTER = 2 * 3600
local OLD_AFTER = 24 * 3600
local MAX_AUCTIONS = 12 -- whole listings kept per item, cheapest first

local function House()
  local key = U.HouseKey()
  local prices = ns.db.prices[key]
  if not prices then
    prices = {}
    ns.db.prices[key] = prices
  end
  return prices, key
end

-- listings: array of { unit = copper per item, qty = n, buyout = copper for the whole listing },
-- or { unit, qty, single = true } for qty one-item auctions at unit each (an item search row).
-- Bid-only listings must be filtered out.
-- t: when the listings were read (default now).
function Pricing:Store(itemID, listings, source, t)
  if not itemID then return end
  t = t or U.Now()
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
  -- the cheapest whole listings, for items bought per auction
  local whole = {}
  for _, l in ipairs(listings) do
    if l.single then
      for _ = 1, math.min(l.qty, MAX_AUCTIONS) do whole[#whole + 1] = { l.unit, 1 } end
    else
      whole[#whole + 1] = { l.buyout or math.floor(l.unit * l.qty + 0.5), l.qty }
    end
  end
  table.sort(whole, function(a, b)
    if a[1] ~= b[1] then return a[1] < b[1] end
    return a[2] > b[2]
  end)
  for i = #whole, MAX_AUCTIONS + 1, -1 do whole[i] = nil end
  local prices = House()
  if #ladder == 0 then
    prices[itemID] = { t = t, src = source, total = 0 } -- seen as "none listed"
  else
    prices[itemID] = { t = t, src = source, total = total, min = ladder[1], ladder = ladder, auctions = whole }
  end
end

function Pricing:Get(itemID)
  if not itemID or not ns.db then return nil end
  return (House())[itemID]
end

-- "item" (sold per auction) or "commodity" (sold per unit). Learned from AH searches; writs and
-- gear are items; anything else counts as a commodity until a search says otherwise.
local GetInstant = (C_Item and C_Item.GetItemInfoInstant) or GetItemInfoInstant
function Pricing:Kind(itemID)
  if not itemID then return nil end
  local known = ns.db and ns.db.itemKind[itemID]
  if known then return known end
  local D = ns.Data
  if D.WRIT_ITEM_FIRST and itemID >= D.WRIT_ITEM_FIRST and itemID <= D.WRIT_ITEM_LAST then return "item" end
  if GetInstant then
    local ok, _, _, _, _, _, classID = pcall(GetInstant, itemID)
    if ok and (classID == 2 or classID == 4) then return "item" end -- weapons, armor
  end
  return "commodity"
end

function Pricing:SetKind(itemID, kind)
  if itemID and ns.db and ns.db.itemKind[itemID] ~= kind then ns.db.itemKind[itemID] = kind end
end

-- Cheapest set of whole listings with at least `need` units (each listing bought once).
-- list: array of { buyout, qty } (or { buyout = , qty = }). Returns cost, enough, picks (indexes).
function Pricing:CheapestCover(list, need)
  need = math.max(1, need or 1)
  local n = #list
  if n == 0 then return nil, false, {} end
  local function B(a) return a.buyout or a[1] end
  local function Q(a) return a.qty or a[2] or 1 end
  local INF = math.huge
  local cost, pick = { [0] = 0 }, { [0] = {} }
  for q = 1, need do cost[q] = INF end
  for i = 1, n do
    local a = list[i]
    for q = need, 1, -1 do -- 0/1 knapsack, "at least q units"
      local from = math.max(0, q - Q(a))
      if cost[from] ~= INF and cost[from] + B(a) < cost[q] then
        cost[q] = cost[from] + B(a)
        local p = {}
        for k, v in ipairs(pick[from]) do p[k] = v end
        p[#p + 1] = i
        pick[q] = p
      end
    end
  end
  if cost[need] == INF then -- fewer units listed than needed: everything there is
    local all, picks = 0, {}
    for i = 1, n do all = all + B(list[i]); picks[i] = i end
    return all, false, picks
  end
  return cost[need], true, pick[need]
end

-- Cost to buy qty units: copper, enough (false if fewer were listed), scan time.
-- Returns nil if the item was never priced.
function Pricing:Cost(itemID, qty)
  local rec = self:Get(itemID)
  if not rec then return nil end
  qty = qty or 1
  if not rec.ladder then return nil, false, rec.t end
  if rec.auctions and #rec.auctions > 0 and self:Kind(itemID) == "item" then
    local cost, enough = self:CheapestCover(rec.auctions, qty)
    if not enough and rec.total and rec.total >= qty then
      -- more were listed than we kept: the rest at the dearest unit price we know
      local last = rec.auctions[#rec.auctions]
      local have = 0
      for _, a in ipairs(rec.auctions) do have = have + (a[2] or 1) end
      return cost + math.max(0, qty - have) * math.ceil(last[1] / math.max(1, last[2] or 1)), true, rec.t
    end
    return cost, enough, rec.t
  end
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

-- A money table cell (see W.Table): coloured by the price's age; * = fewer listed than needed.
function Pricing:Cell(copper, t, enough, mark)
  if copper == nil then return nil end
  local fresh = self:Freshness(t)
  local color = fresh == "old" and U.COLOR.red or (fresh == "stale" and U.COLOR.gray or U.COLOR.white)
  return { copper, color = color, mark = (enough == false) and "*" or mark }
end

-- Money text coloured by age; "?" if unknown, "none" if not listed.
function Pricing:Format(copper, t, enough)
  if copper == nil then
    if t then return U.Color(U.COLOR.dim, L["none listed"]) end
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
-- The recipe is shown for information only (known / its AH price); it isn't part of the cost.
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

ns:AddCommand("prices", L["show how many prices are stored for this auction house"], function()
  local _, key = House()
  ns:Print((L["%d prices for %s, last full scan %s."]):format(Pricing:Count(), key, U.Ago(Pricing:LastFullScan())))
end)
