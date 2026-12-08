-- Waylaid Crates: what you carry, which bundle you can fill, what it costs on the AH, and the
-- Merchant's Favor each one pays (learned from your turn-ins).
local _, ns = ...
local L = ns.L

local Crates = {}
ns.Crates = Crates

function Crates:All()
  return ns.Data.Crates
end

-- Per-option progress. "have" counts bag (and bank) items plus anything already inside a
-- partially filled crate of this type. A bundle marked unusable (the crate refuses it) is shown
-- but never counts as the best one.
function Crates:Status(crate)
  local inv = ns.Inventory:GetCrateState(crate.key)
  local s = {
    unfilled = inv and inv.unfilled or 0,
    sealed = inv and inv.sealed or 0,
    options = {},
    bestIndex = nil,
    bestRatio = -1,
  }
  for i, opt in ipairs(crate.options) do
    local id = ns.Items:GetID(opt.name)
    local have = (id and ns.Inventory:Count(id) or 0) + (inv and inv.progress[i] or 0)
    local state
    if have >= opt.qty then state = "full" elseif have > 0 then state = "partial" else state = "none" end
    s.options[i] = { have = have, need = opt.qty, state = state, itemID = id, unusable = opt.unusable }
    local ratio = math.min(have / opt.qty, 1)
    if not opt.unusable and ratio > s.bestRatio then s.bestRatio, s.bestIndex = ratio, i end
  end
  if s.sealed > 0 then
    s.state = "sealed"
  elseif s.bestRatio >= 1 then
    s.state = "full"
  elseif s.bestRatio > 0 then
    s.state = "partial"
  else
    s.state = "none"
  end
  return s
end

-- AH cost per option: full bundle and missing-only. Returns a table or nil if nothing is priced.
function Crates:Cost(crate, status)
  status = status or self:Status(crate)
  local P = ns.Pricing
  local out = { options = {} }
  for i, opt in ipairs(crate.options) do
    local id = status.options[i].itemID
    local full, enough, age = P:Cost(id, opt.qty)
    local missingQty = math.max(0, opt.qty - status.options[i].have)
    local missing = missingQty == 0 and 0 or select(1, P:Cost(id, missingQty))
    out.options[i] = { full = full, missing = missing, enough = enough, age = age }
    if full and not opt.unusable and (not out.cheapest or full < out.cheapest) then
      out.cheapest, out.cheapestIndex, out.age = full, i, age
    end
    if missing and not opt.unusable and (not out.cheapestMissing or missing < out.cheapestMissing) then
      out.cheapestMissing, out.cheapestMissingIndex = missing, i
    end
  end
  local crateID = ns.Items:GetID(crate.name)
  out.crateID = crateID
  out.cratePrice = crateID and P:Cost(crateID, 1) or nil
  if out.cheapest then
    out.perFavor = out.cheapest / crate.favor
  end
  return out
end

-- Which crate an item is, by item ID: works in any client language once the IDs are known
-- (unfilled crates are built in; sealed and unread ones are learned by name on English clients).
local byID
ns:Subscribe("ITEM_ID_LEARNED", function() byID = nil end)
function Crates:FromItem(itemID, name)
  if itemID then
    if not byID then
      byID = {}
      local byShortName = {}
      for _, c in ipairs(ns.Data.Crates) do
        byShortName[c.short] = c
        local id = ns.Items:GetID(c.name)
        if id then byID[id] = { c, "crate" } end
      end
      local unread = ns.Items:GetID("Waylaid Crate")
      if unread then byID[unread] = { false, "unread" } end
      ns.Items:EachKnown(function(n, id)
        if not byID[id] and n:find("Sealed", 1, true) then
          local best -- the longest crate name it contains ("Earthly Expert Herbs" over "Expert Herbs")
          for short, c in pairs(byShortName) do
            if n:find(short, 1, true) and (not best or #short > #best.short) then best = c end
          end
          if best then byID[id] = { best, "sealed" } end
        end
      end)
    end
    local hit = byID[itemID]
    if hit then return hit[1] or nil, hit[2] end
  end
  if ns.isEnglish then return self:FromItemName(name) end
  return nil
end

-- Which crate an item is, by name: crate, "crate" | "sealed"; or nil, "unread" for a plain
-- "Waylaid Crate" whose label hasn't been read yet.
local byShort
function Crates:FromItemName(name)
  if type(name) ~= "string" then return nil end
  if name == "Waylaid Crate" then return nil, "unread" end
  if not byShort then
    byShort = {}
    for _, c in ipairs(ns.Data.Crates) do byShort[c.short] = c end
  end
  local prefix = ns.Data.CRATE_PREFIX
  if ns.U.StartsWith(name, prefix) then
    local c = byShort[name:sub(#prefix + 1)]
    if c then return c, "crate" end
  end
  if name:find("Sealed", 1, true) then
    for short, c in pairs(byShort) do
      if name:find(short, 1, true) then return c, "sealed" end
    end
  end
  return nil
end

function Crates:Summary()
  local s = { sealed = 0, sealedFavor = 0, unfilled = 0, fillable = 0, unread = ns.Inventory:GetUnreadCrates() }
  for _, crate in ipairs(ns.Data.Crates) do
    local st = self:Status(crate)
    s.sealed = s.sealed + st.sealed
    s.sealedFavor = s.sealedFavor + st.sealed * crate.favor
    s.unfilled = s.unfilled + st.unfilled
    if st.unfilled > 0 and st.bestRatio >= 1 then s.fillable = s.fillable + 1 end
  end
  return s
end

---------------------------------------------------------------------------
-- A Forged Delivery Receipt works on any empty Waylaid Crate, so the cheapest crate on the AH
-- is the price of its reputation.
---------------------------------------------------------------------------
function Crates:EmptyCrateIDs()
  local ids, seen = {}, {}
  local level = UnitLevel and UnitLevel("player")
  for _, c in ipairs(ns.Data.Crates) do
    local id = ns.Items:GetID(c.name)
    if id and not seen[id] and (not level or level <= 0 or c.level <= level) then
      seen[id] = true
      ids[#ids + 1] = id
    end
  end
  local plain = ns.Items:GetID("Waylaid Crate")
  if plain and not seen[plain] then ids[#ids + 1] = plain end
  return ids
end

-- itemID, price, time of the cheapest empty crate on the AH; since = only prices searched after it.
function Crates:CheapestCrate(since)
  local bestID, best, bestT
  for _, id in ipairs(self:EmptyCrateIDs()) do
    local price, _, t = ns.Pricing:Cost(id, 1)
    if price and (not since or (t and t >= since)) and (not best or price < best) then
      bestID, best, bestT = id, price, t
    end
  end
  return bestID, best, bestT
end

---------------------------------------------------------------------------
-- Merchant's Favor per crate, learned from your turn-ins: when your Favor goes up and exactly one
-- sealed crate leaves your bags within a few seconds of it, that's what the crate paid. The
-- Performance Bonus (a Legacy perk) sometimes doubles it, so the lowest of the last few counts.
-- A crate you haven't handed in yet takes the value of one like it (same tier and goods kind).
---------------------------------------------------------------------------
local RECENT = 5      -- turn-ins kept per crate
local WINDOW = 3      -- seconds of quiet that close a burst of events

local byKey
local function CrateByKey(key)
  if not byKey then
    byKey = {}
    for _, c in ipairs(ns.Data.Crates) do byKey[c.key] = c end
  end
  return byKey[key]
end

-- The Favor your own turn-ins of this crate show, or nil.
local function OwnFavor(crate)
  local rec = ns.db and ns.db.crateFavor[crate.key]
  if not (rec and rec.recent and #rec.recent > 0) then return nil end
  local low = math.huge
  for _, v in ipairs(rec.recent) do low = math.min(low, v) end
  -- one turn-in that paid exactly double a confirmed guide value was a Performance Bonus
  if #rec.recent == 1 and crate.guideConfirmed and low == crate.guideFavor * 2 then return crate.guideFavor end
  return low
end

-- Apply what your turn-ins showed to every crate (crate.favor, favorConfirmed, favorSource, silver).
function Crates:ApplyFavor()
  local learned = {}
  for _, c in ipairs(ns.Data.Crates) do learned[c.key] = OwnFavor(c) end
  for _, c in ipairs(ns.Data.Crates) do
    local own, similar = learned[c.key], nil
    if not own then
      for _, o in ipairs(ns.Data.Crates) do
        local v = learned[o.key]
        if v and o.tier == c.tier and o.kind == c.kind and (not similar or v < similar) then similar = v end
      end
    end
    local value = own or similar
    if value then
      c.favor, c.favorConfirmed, c.favorSource = value, true, own and "yours" or "similar"
    else
      c.favor, c.favorConfirmed, c.favorSource = c.guideFavor, c.guideConfirmed, "guide"
    end
    c.silver = c.favor * 50
  end
end

function Crates:LearnFavor(crate, amount)
  if not (crate and amount and amount > 0 and amount < 1000) then return end
  local rec = ns.db.crateFavor[crate.key] or { recent = {}, n = 0 }
  ns.db.crateFavor[crate.key] = rec
  local before = crate.favor
  local wasConfirmed = crate.favorConfirmed
  local low = OwnFavor(crate)
  if low and amount >= low * 2 then rec.bonus = (rec.bonus or 0) + 1 end
  table.insert(rec.recent, amount)
  while #rec.recent > RECENT do table.remove(rec.recent, 1) end
  rec.n = (rec.n or 0) + 1
  rec.t = ns.U.Now()
  self:ApplyFavor()
  ns:Log("I", ("crate Favor: %s paid %d (now counted as %d, %d turn-ins)"):format(crate.short, amount, crate.favor, rec.n))
  if crate.favor ~= before or not wasConfirmed then
    ns:Print(L["%s pays %d %s (from your turn-in)."]:format(ns.UI.CrateView and ns.UI.CrateView.ShortName(crate) or crate.short,
      crate.favor, ns.Reputation:FavorName()))
  end
  ns:Fire("CRATES_UPDATED")
end

local events = {}   -- { kind = "favor" | "crate", amount | crate | multi }
local quietToken = 0
local lastSealed, lastFavor

local function Evaluate()
  local favor, crate = {}, {}
  for _, e in ipairs(events) do
    if e.kind == "favor" then favor[#favor + 1] = e else crate[#crate + 1] = e end
  end
  wipe(events)
  if #favor == 1 and #crate == 1 and crate[1].crate then
    Crates:LearnFavor(crate[1].crate, favor[1].amount)
  elseif #favor > 0 and #crate > 0 then
    ns:Log("I", ("crate Favor: %d Favor gains and %d crate turn-ins at once, not counted"):format(#favor, #crate))
  end
end

local function Note(e)
  events[#events + 1] = e
  quietToken = quietToken + 1
  local token = quietToken
  ns.After(WINDOW, function() if token == quietToken then Evaluate() end end, "crate favor check")
end

-- sealed crates leaving your bags
ns:Subscribe("INVENTORY_UPDATED", function()
  local now = {}
  for _, c in ipairs(ns.Data.Crates) do
    local st = ns.Inventory:GetCrateState(c.key)
    now[c.key] = st and st.sealed or 0
  end
  if lastSealed then
    local gone, which = 0, nil
    for key, n in pairs(lastSealed) do
      local d = n - (now[key] or 0)
      if d > 0 then gone, which = gone + d, key end
    end
    if gone == 1 then Note({ kind = "crate", crate = CrateByKey(which) }) elseif gone > 1 then Note({ kind = "crate", multi = true }) end
  end
  lastSealed = now
end)

-- Merchant's Favor going up
ns:On("CURRENCY_DISPLAY_UPDATE", function(_, currency)
  if currency and currency ~= ns.Data.MERCHANTS_FAVOR_CURRENCY then return end
  local favor = ns.Reputation:GetFavor()
  if type(favor) ~= "number" or ns.U.IsSecret(favor) then return end
  if lastFavor and favor > lastFavor then Note({ kind = "favor", amount = favor - lastFavor }) end
  lastFavor = favor
end)

ns:Subscribe("LOGIN", function()
  local favor = ns.Reputation:GetFavor()
  if type(favor) == "number" and not ns.U.IsSecret(favor) then lastFavor = favor end
end)
ns:Subscribe("DB_READY", function() Crates:ApplyFavor() end)

ns:AddDiagnostic("crate favor", function()
  local parts = {}
  for _, c in ipairs(ns.Data.Crates) do
    local rec = ns.db.crateFavor[c.key]
    if rec then parts[#parts + 1] = ("%s %d (%s; %d turn-ins, %d doubled)"):format(c.short, c.favor,
      table.concat(rec.recent or {}, "/"), rec.n or 0, rec.bonus or 0) end
  end
  ns:Log("I", "crate Favor from your turn-ins: " .. (#parts > 0 and table.concat(parts, ", ") or "none yet"))
end)
