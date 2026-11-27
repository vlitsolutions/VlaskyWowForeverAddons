-- Waylaid Crates: what you carry, which bundle you can fill, and what it costs on the AH.
local _, ns = ...

local Crates = {}
ns.Crates = Crates

function Crates:All()
  return ns.Data.Crates
end

-- Per-option progress. "have" counts bag (and bank) items plus anything already inside a
-- partially filled crate of this type.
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
    s.options[i] = { have = have, need = opt.qty, state = state, itemID = id }
    local ratio = math.min(have / opt.qty, 1)
    if ratio > s.bestRatio then s.bestRatio, s.bestIndex = ratio, i end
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
    if full and (not out.cheapest or full < out.cheapest) then
      out.cheapest, out.cheapestIndex, out.age = full, i, age
    end
    if missing and (not out.cheapestMissing or missing < out.cheapestMissing) then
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
