-- Recipe vendors at the camps: scan what they sell (item IDs, Favor cost, reputation gate,
-- already known) whenever you open one, and merge it with the seed recipe list.
local _, ns = ...
local U = ns.U

local Vendor = {}
ns.Vendor = Vendor

local vendorByName = {} -- [npc name] = { side, prof }

-- "Requires %s - %s" -> "^Requires (.+) %- (.+)$" (works for any client language)
local function FormatToPattern(fmt)
  if type(fmt) ~= "string" then return nil end
  local p = fmt:gsub("([%(%)%.%+%-%*%?%[%]%^%$])", "%%%1")
  p = p:gsub("%%s", "(.+)")
  p = p:gsub("%%d", "(%%d+)")
  return "^" .. p .. "$"
end

local REQ_REP_PATTERN = FormatToPattern(ITEM_REQ_REPUTATION) or "^Requires (.+) %- (.+)$"
local REQ_SKILL_PATTERN = FormatToPattern(ITEM_MIN_SKILL) or "^Requires (.+) %((%d+)%)$"
local KNOWN_TEXT = ITEM_SPELL_KNOWN or "Already known"

local function StripPrefix(prof, name)
  local prefix = ns.Data.RECIPE_PREFIX[prof]
  if prefix and U.StartsWith(name, prefix) then return name:sub(#prefix + 1) end
  return name
end

local function MerchantItemInfo(i)
  if C_MerchantFrame and C_MerchantFrame.GetItemInfo then
    local info = C_MerchantFrame.GetItemInfo(i)
    if info then return info.name, info.isPurchasable end
  elseif GetMerchantItemInfo then
    local name, _, _, _, _, isPurchasable = GetMerchantItemInfo(i)
    return name, isPurchasable
  end
end

local function FavorCost(i)
  if not (GetMerchantItemCostInfo and GetMerchantItemCostItem) then return nil end
  local n = GetMerchantItemCostInfo(i) or 0
  for j = 1, n do
    local _, value, link, currencyName = GetMerchantItemCostItem(i, j)
    local currencyID = type(link) == "string" and tonumber(link:match("currency:(%d+)"))
    if currencyID == ns.Data.MERCHANTS_FAVOR_CURRENCY or (currencyName and currencyName:find("Favor", 1, true)) then
      return value
    end
  end
  return nil
end

local function ReadTooltip(i)
  local out = {}
  if not (C_TooltipInfo and C_TooltipInfo.GetMerchantItem) then return out end
  local ok, data = pcall(C_TooltipInfo.GetMerchantItem, i)
  if not ok or not data or not data.lines then return out end
  for _, line in ipairs(data.lines) do
    local text = line.leftText
    if type(text) == "string" and not U.IsSecret(text) then
      if text == KNOWN_TEXT then out.known = true end
      local faction, standing = text:match(REQ_REP_PATTERN)
      if faction and standing then out.rep = standing end
      local _, skill = text:match(REQ_SKILL_PATTERN)
      if skill then out.skill = tonumber(skill) end
    end
  end
  return out
end

function Vendor:Scan()
  local npc = UnitName("npc")
  local v = npc and vendorByName[npc]
  if not v or not GetMerchantNumItems then return end
  local items = {}
  for i = 1, GetMerchantNumItems() do
    local name, isPurchasable = MerchantItemInfo(i)
    local link = GetMerchantItemLink and GetMerchantItemLink(i)
    local itemID = U.ItemIDFromLink(link)
    if name and itemID then
      ns.Items:Learn(name, itemID, "vendor")
      local tip = ReadTooltip(i)
      items[#items + 1] = {
        itemID = itemID,
        fullName = name,
        name = StripPrefix(v.prof, name),
        cost = FavorCost(i),
        rep = tip.rep,
        skill = tip.skill,
        known = tip.known or nil,
        purchasable = isPurchasable and true or false,
      }
      if tip.known then
        local key = U.CharacterKey()
        ns.db.recipeKnown[key] = ns.db.recipeKnown[key] or {}
        ns.db.recipeKnown[key][itemID] = true
      end
    end
  end
  if #items == 0 then return end
  ns.db.vendors[v.side] = ns.db.vendors[v.side] or {}
  ns.db.vendors[v.side][v.prof] = { t = U.Now(), npc = npc, items = items }
  local withCost, withRep, known = 0, 0, 0
  for _, it in ipairs(items) do
    if it.cost then withCost = withCost + 1 end
    if it.rep then withRep = withRep + 1 end
    if it.known then known = known + 1 end
  end
  ns:Log("I", ("vendor scan: %s (%s) - %d items, %d with a Favor cost, %d with a reputation requirement, %d already known"):format(
    tostring(npc), v.prof, #items, withCost, withRep, known))
  ns:Fire("RECIPES_UPDATED")
end

-- Recipes for a profession: the latest vendor scan (any side; lists are identical) or the seed list.
-- Each entry: { name, fullName, itemID, cost, rep, skill, level, known, source }
function Vendor:GetRecipes(prof)
  local side = U.PlayerSide()
  local scan = (side and ns.db.vendors[side] and ns.db.vendors[side][prof])
  if not scan then
    for _, sideData in pairs(ns.db.vendors) do
      if sideData[prof] then scan = sideData[prof]; break end
    end
  end
  local prefix = ns.Data.RECIPE_PREFIX[prof] or ""
  local known = ns.db.recipeKnown[U.CharacterKey()] or {}
  local out = {}
  local seedByName = {}
  for _, r in ipairs(ns.Data.Recipes) do
    if r.prof == prof then seedByName[r.name] = r end
  end
  if scan then
    for _, it in ipairs(scan.items) do
      local seed = seedByName[it.name]
      out[#out + 1] = {
        name = it.name, fullName = it.fullName, itemID = it.itemID,
        cost = it.cost or (seed and seed.cost), rep = it.rep or (seed and seed.rep) or "Neutral",
        skill = it.skill or (seed and seed.skill), level = seed and seed.level,
        known = known[it.itemID] or false, source = "vendor", scanned = scan.t,
      }
    end
  else
    for _, r in ipairs(ns.Data.Recipes) do
      if r.prof == prof then
        local fullName = prefix .. r.name
        local id = ns.Items:GetID(fullName)
        out[#out + 1] = {
          name = r.name, fullName = fullName, itemID = id, cost = r.cost, rep = r.rep,
          skill = r.skill, level = r.level, known = id and known[id] or false, source = "guide",
        }
      end
    end
  end
  return out, scan
end

-- Does this character know the recipe item? Uses saved vendor scans and the item tooltip.
function Vendor:IsRecipeKnown(recipeItemID)
  if not recipeItemID then return false end
  local known = ns.db.recipeKnown[U.CharacterKey()]
  if known and known[recipeItemID] then return true end
  if C_TooltipInfo and C_TooltipInfo.GetItemByID then
    local ok, data = pcall(C_TooltipInfo.GetItemByID, recipeItemID)
    if ok and data and data.lines then
      for _, line in ipairs(data.lines) do
        if line.leftText == KNOWN_TEXT then
          ns.db.recipeKnown[U.CharacterKey()] = known or {}
          ns.db.recipeKnown[U.CharacterKey()][recipeItemID] = true
          return true
        end
      end
    end
  end
  return false
end

ns:Subscribe("DB_READY", function()
  for side, f in pairs(ns.Data.Factions) do
    for prof, npc in pairs(f.vendors) do vendorByName[npc] = { side = side, prof = prof } end
  end
end)

local scanQueued
local function QueueScan()
  if scanQueued then return end
  scanQueued = true
  ns.After(0.5, function()
    scanQueued = false
    Vendor:Scan()
  end)
end
ns:On("MERCHANT_SHOW", QueueScan)
ns:On("MERCHANT_UPDATE", QueueScan)

ns:AddDiagnostic("vendors", function()
  local parts = {}
  for side, profs in pairs(ns.db.vendors) do
    for prof, rec in pairs(profs) do
      parts[#parts + 1] = ("%s %s: %d items from %s, %s"):format(side, prof, #(rec.items or {}), tostring(rec.npc), U.Ago(rec.t))
    end
  end
  table.sort(parts)
  ns:Log("I", "vendor scans: " .. (#parts > 0 and table.concat(parts, "; ") or "none yet (open each profession vendor at your camp once)"))
end)
