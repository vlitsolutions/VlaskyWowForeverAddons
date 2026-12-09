-- Recipe vendors at the camps, and what each Merchant's Favor recipe makes and needs.
--
-- Vendor lists (item IDs, Favor cost, reputation gate, known): your own scan when you open a
-- vendor, else the list built in from an earlier scan (Data/Recipes.lua), else the guide list.
--
-- Recipe details (ns.RecipeInfo): the item a recipe makes and its reagents, from (best first)
--   tradeskill - your profession window (C_TradeSkillUI recipe schematics: exact item IDs)
--   schematic  - the recipe's spell, read the same way without opening anything
--   tooltip    - the recipe item's tooltip: the made item's name and the "Requires A (2), B" line.
--                Read by item ID after login, so no vendor visit is needed.
--   built-in   - ns.Data.RecipeDetails, from an earlier scan (tools/bake_saved_data.py)
-- Saved account-wide in ns.db.recipeInfo["Profession:Recipe"].
local _, ns = ...
local L = ns.L
local U = ns.U

local Vendor = {}
ns.Vendor = Vendor
local RI = {}
ns.RecipeInfo = RI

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
local REQ_ANY_PATTERN = FormatToPattern(ITEM_REQ_SKILL) or "^Requires (.+)$"
local REQ_LEVEL_PATTERN = FormatToPattern(ITEM_MIN_LEVEL) or "^Requires Level (%d+)$"
local REQUIRES_WORD = (type(ITEM_REQ_SKILL) == "string" and ITEM_REQ_SKILL:match("^(.-)%s*%%s")) or "Requires"
local KNOWN_TEXT = ITEM_SPELL_KNOWN or "Already known"
local USE_TEXT = (type(ITEM_SPELL_TRIGGER_ONUSE) == "string" and ITEM_SPELL_TRIGGER_ONUSE) or "Use:"
local REAGENTS_LABEL = ((type(SPELL_REAGENTS) == "string" and SPELL_REAGENTS) or "Reagents:"):gsub("|n", ""):gsub("%s+$", "")
local RETRIEVING = (type(RETRIEVING_ITEM_INFO) == "string" and RETRIEVING_ITEM_INFO) or "Retrieving item information"
local SELL_PRICE = (type(SELL_PRICE) == "string" and SELL_PRICE) or "Sell Price"

-- Standing names: the client's own (localized) and English, to the English names used here.
local STANDING_NAME = { [4] = "Neutral", [5] = "Friendly", [6] = "Honored", [7] = "Revered", [8] = "Exalted" }
local STANDINGS = {}
for i, label in ipairs({ "Hated", "Hostile", "Unfriendly", "Neutral", "Friendly", "Honored", "Revered", "Exalted" }) do
  STANDINGS[label] = i
end
for i = 4, 8 do
  local label = _G["FACTION_STANDING_LABEL" .. i]
  if type(label) == "string" then STANDINGS[label] = i end
end

-- "Requires Tailoring (75)" is a skill requirement, "Requires Linen Cloth (2)" a reagent.
local SKILL_NAMES = {
  ["First Aid"] = true, Fishing = true, Herbalism = true, Mining = true, Skinning = true, Riding = true,
  Lockpicking = true, Poisons = true, Jewelcrafting = true, Inscription = true,
}

local function StripPrefix(prof, name)
  local prefix = ns.Data.RECIPE_PREFIX[prof]
  if prefix and U.StartsWith(name, prefix) then return name:sub(#prefix + 1) end
  return name
end

function RI.Key(prof, name) return tostring(prof) .. ":" .. tostring(name) end

-- "Sentinel's Wristguards" and "Sentinel's Wristguard", "Off-Hand" and "Off Hand" are the same
-- recipe: the guide and the vendor spell some names differently.
local function Norm(name)
  return (tostring(name):lower():gsub("[^%w]", ""):gsub("s$", ""))
end
RI.Norm = Norm

-- The guide's rule of thumb, for a vendor recipe the guide doesn't list.
local GATE_BY_COST = { [30] = "Neutral", [45] = "Neutral", [60] = "Friendly", [120] = "Friendly", [90] = "Honored", [180] = "Honored", [240] = "Honored" }

---------------------------------------------------------------------------
-- Tooltip lines
---------------------------------------------------------------------------
local LINE = (Enum and Enum.TooltipDataLineType) or {}

local function FactionNamed(text)
  for _, f in pairs(ns.Data.Factions) do
    if f.name and text:find(f.name, 1, true) then return true end
  end
  return false
end

-- A reputation requirement in any wording that names a supply faction and a standing.
local function RepFromLine(text)
  local _, standing = text:match(REQ_REP_PATTERN)
  standing = standing and U.Trim(standing)
  if standing and STANDINGS[standing] then return STANDING_NAME[STANDINGS[standing]] end
  if FactionNamed(text) then
    local best
    for label, i in pairs(STANDINGS) do
      if i >= 4 and text:find(label, 1, true) and (not best or #label > #best.label) then best = { label = label, i = i } end
    end
    if best then return STANDING_NAME[best.i] end
  end
  return nil
end

local function IsRequirement(text)
  if text:match(REQ_LEVEL_PATTERN) then return true end
  if RepFromLine(text) then return true end
  local what = text:match(REQ_SKILL_PATTERN)
  if what and (SKILL_NAMES[what] or ns.Data.RECIPE_PREFIX[what]) then return true end
  return false
end

-- "Linen Cloth (2), Coarse Thread" -> { {name, n} }; also "2x Linen Cloth", "Linen Cloth x2".
local function ParseReagentList(text)
  local list = {}
  for part in (text .. ","):gmatch("%s*(.-)%s*,") do
    if part ~= "" then
      local name, n = part:match("^(.-)%s*%((%d+)%)$")
      if not name then
        local have, need
        name, have, need = part:match("^(.-)%s*%((%d+)/(%d+)%)$")
        n = need
      end
      if not name then n, name = part:match("^(%d+)%s*[xX]%s+(.+)$") end
      if not name then name, n = part:match("^(.-)%s+[xX](%d+)$") end
      if not name then name, n = part, 1 end
      name = U.Trim(name)
      if name ~= "" then list[#list + 1] = { name = name, n = tonumber(n) or 1 } end
    end
  end
  return list
end
RI.ParseReagentList = ParseReagentList

-- "Use: Teaches you how to craft Lesser Mageblood Elixir." -> "Lesser Mageblood Elixir"
local function TaughtName(text)
  local rest = text
  if U.StartsWith(rest, USE_TEXT) then rest = U.Trim(rest:sub(#USE_TEXT + 1)) end
  local name = rest:match("^Teaches you how to %a+ (.-)%.?$")
  if not name then return nil end
  name = name:gsub("^an? ", ""):gsub("^the ", "")
  return name ~= "" and name or nil
end
RI.TaughtName = TaughtName

-- Everything a recipe item's tooltip says: known, reputation gate, skill, the made item's name,
-- its reagents. recipeName = the recipe's name without "Recipe: " (the made item, usually).
-- Two layouts:
--   classic:  Use: Teaches you... / the made item's lines / Requires <reagents>
--   Forever:  a nested block with the made item's tooltip ("Retrieving item information" while it
--             loads) / Use: Teaches you how to craft X. / <reagents> / Requires <Skill> (n)
function RI.ParseTooltip(lines, recipeName)
  local out = {}
  local phase = "recipe" -- until the "Use: Teaches you..." line, then the made item and reagents
  local nested = false
  local reagentText, reagentLines
  for _, line in ipairs(lines or {}) do
    local sid = line.spellID
    if type(sid) == "number" and not U.IsSecret(sid) then -- the "Use: Teaches you..." line may name its spell
      out.spellIDs = out.spellIDs or {}
      out.spellIDs[#out.spellIDs + 1] = sid
    end
    if phase == "recipe" and LINE.NestedBlock and line.type == LINE.NestedBlock then nested = true end
    local raw = line.leftText
    if type(raw) == "string" and not U.IsSecret(raw) then
      local text = U.Trim(ns.CleanText(raw))
      local isError = (LINE.ErrorLine and line.type == LINE.ErrorLine) or (text ~= "" and text:find(RETRIEVING, 1, true))
      if isError then out.incomplete = true end -- something is still loading: read it again later
      if text == KNOWN_TEXT then out.known = true end
      local rep = RepFromLine(text)
      if rep then out.rep = rep end
      if not out.skill then
        local what, skill = text:match(REQ_SKILL_PATTERN)
        if skill and (phase == "recipe" or (nested and (SKILL_NAMES[what] or ns.Data.RECIPE_PREFIX[what]))) then out.skill = tonumber(skill) end
      end
      if phase == "recipe" then
        local learn = LINE.ItemSpellTriggerLearn and line.type == LINE.ItemSpellTriggerLearn
        if learn or (not nested and U.StartsWith(text, USE_TEXT)) then
          phase = "made"
          if nested then
            out.createdName = TaughtName(text)
            out.createdFromLearn = out.createdName ~= nil
          end
        end
      elseif reagentLines then -- the lines after a "Reagents:" header
        if text == "" then reagentLines = nil else reagentLines[#reagentLines + 1] = text end
      elseif text ~= "" and not isError then
        local isSell = (LINE.SellPrice and line.type == LINE.SellPrice) or U.StartsWith(text, SELL_PRICE)
        local isRequirement = (LINE.UsageRequirement and line.type == LINE.UsageRequirement) or IsRequirement(text)
        local rest = text:match(REQ_ANY_PATTERN)
        if U.StartsWith(text, REAGENTS_LABEL) then
          local after = U.Trim(text:sub(#REAGENTS_LABEL + 1))
          if after ~= "" then reagentText = after else reagentLines = {} end
        elseif rest and not isRequirement then
          reagentText = rest -- the last one wins: it comes after the made item's own lines
        elseif nested then
          if not reagentText and not isSell and not rest and not isRequirement then
            reagentText = text -- Forever: the reagents follow "Use:" as a plain line
          end
        elseif not out.createdName and not reagentText and not isSell and not rest and not out.incomplete then
          out.createdName = text -- the first line after "Use:" is the made item's name
        elseif out.createdName and not out.slot and line.type == LINE.EquipSlot then
          out.slot = text
        end
      end
    end
  end
  if reagentLines and #reagentLines > 0 then reagentText = table.concat(reagentLines, ", ") end
  if reagentText then out.reagents = ParseReagentList(reagentText) end
  if out.createdName and recipeName and out.createdName ~= recipeName and out.createdName:lower() ~= recipeName:lower() then
    out.createdOther = true -- makes something with another name (a transmute, say)
  end
  return out
end

-- Every line as "type:text", for the log (to check the format when parsing finds nothing).
local function DescribeLines(lines)
  local parts = {}
  for i, line in ipairs(lines or {}) do
    local text = line.leftText
    if U.IsSecret(text) then text = "<secret>" end
    local right = line.rightText
    if U.IsSecret(right) then right = "<secret>" end
    local extra = {}
    for k, v in pairs(line) do
      if k ~= "leftText" and k ~= "rightText" and k ~= "type" and k ~= "lineIndex" and not U.IsSecret(v)
        and (type(v) == "number" or type(v) == "string" or type(v) == "boolean") then
        extra[#extra + 1] = tostring(k) .. "=" .. ns.CleanText(tostring(v))
      end
    end
    table.sort(extra)
    parts[#parts + 1] = ("%d:%s:%s%s%s"):format(i, tostring(line.type), ns.CleanText(tostring(text or "")),
      right and right ~= "" and (" | " .. ns.CleanText(tostring(right))) or "",
      #extra > 0 and (" {" .. table.concat(extra, ",") .. "}") or "")
  end
  return table.concat(parts, " || ")
end
RI.DescribeLines = DescribeLines

---------------------------------------------------------------------------
-- Recipe details store
---------------------------------------------------------------------------
-- wowhead: reagents from Wowhead's copy of the game data, built in when nobody could read a changed
-- recipe in game (tools/bake_wowhead_recipes.py)
local RANK = { api = 0, builtin = 0, tooltip = 1, vendor = 1, wowhead = 1, schematic = 2, tradeskill = 3 }
local GetInstant = (C_Item and C_Item.GetItemInfoInstant) or GetItemInfoInstant

local function InstantID(name)
  if not GetInstant or not name then return nil end
  local ok, id = pcall(GetInstant, name)
  if ok and type(id) == "number" and not U.IsSecret(id) then return id end
  return nil
end

local reagentChecks = {} -- [name] = "pending" | "bad" | itemID

-- Item ID for a reagent named in a tooltip: known IDs, the client's cache, then the classic
-- database (used once the client confirms the name).
function RI:ReagentID(name)
  if not name then return nil end
  local id = ns.Items:GetID(name) or InstantID(name)
  if id then return id end
  local check = reagentChecks[name]
  if type(check) == "number" then return check end
  local cand = ns.Data.ReagentIDs and ns.Data.ReagentIDs[name]
  if not cand or check == "bad" then return nil end
  if check == nil then
    reagentChecks[name] = "pending"
    ns.Items:Load(cand, function(gotID, gotName)
      if type(gotName) == "string" and gotName:lower() == name:lower() then
        reagentChecks[name] = gotID
        ns.Items:Learn(name, gotID, "reagent")
        RI:Changed()
      else
        reagentChecks[name] = "bad"
      end
    end)
  end
  return cand -- shown meanwhile; dropped if the client names it differently
end

local changeQueued
function RI:Changed()
  if changeQueued then return end
  changeQueued = true
  ns.After(0.3, function()
    changeQueued = false
    ns:Fire("RECIPES_UPDATED")
  end, "recipe details changed")
end

-- Read since Blizzard last changed recipe reagents (the December 8, 2026 hotfixes made many
-- reputation recipes cheaper to craft), with an item ID for every reagent: a tooltip read on a
-- non-English client can have names only, which can't be priced.
local function Fresh(info)
  local since = ns.Data.RECIPES_CHANGED_AT
  if not (since and info and info.reagents and (info.t or 0) >= since) then return false end
  for _, r in ipairs(info.reagents) do
    if not r.id then return false end
  end
  return true
end
RI.Fresh = Fresh

-- Live data (this account's game) wins over the built-in data when it has reagents.
function RI:Get(prof, name)
  local key = RI.Key(prof, name)
  local live = ns.db and ns.db.recipeInfo[key]
  local base = (ns.Data.RecipeDetails and ns.Data.RecipeDetails[key])
    or (ns.Data.ApiRecipeDetails and ns.Data.ApiRecipeDetails[key]) -- tools/build_data.py, if it found any
  -- ...unless the built-in data came from a better source (the profession window's exact IDs
  -- beat reagent names read off a tooltip, which needs an English client to match anything).
  -- Either way, a reading taken since Blizzard's last recipe change beats one from before it.
  local liveFresh, baseFresh = Fresh(live), Fresh(base)
  if live and (live.reagents or not base) and (not base
      or (liveFresh and not baseFresh)
      or (liveFresh == baseFresh and (RANK[live.src] or 0) >= (RANK[base.src] or 0))) then
    return live, key
  end
  return base or live, key
end

local function SameReagents(a, b)
  if not a or not b or #a ~= #b then return false end
  for i = 1, #a do
    if a[i].n ~= b[i].n or (a[i].id or a[i].name) ~= (b[i].id or b[i].name) then return false end
  end
  return true
end

-- info = { recipeID, spellID, created, createdName, count, reagents = { {id, name, n} }, enchant }
function RI:Record(prof, name, info, src)
  if not (prof and name and info and ns.db) then return false end
  local key = RI.Key(prof, name)
  local db = ns.db.recipeInfo
  local old = db[key]
  for _, r in ipairs(info.reagents or {}) do
    if r.id and not r.name then r.name = U.ItemName(r.id) end
    if r.name and not r.id then r.id = ns.Items:GetID(r.name) or InstantID(r.name) end -- confirmed IDs only
    if r.name and r.id and not U.IsSecret(r.id) then ns.Items:Learn(r.name, r.id, "recipe") end
  end
  if info.created and not info.createdName then info.createdName = U.ItemName(info.created) end
  if info.createdName and not info.created then info.created = ns.Items:GetID(info.createdName) or InstantID(info.createdName) end
  if info.created and info.createdName then ns.Items:Learn(info.createdName, info.created, "recipe") end
  -- keep the better data, fill in what it lacks; unless it was read before Blizzard last changed
  -- recipes (the December 8, 2026 hotfixes made many cheaper): then this fresh reading wins
  local stale = old and (old.t or 0) < (ns.Data.RECIPES_CHANGED_AT or 0)
  if old and old.reagents and (RANK[old.src] or 0) > (RANK[src] or 0) and not stale then
    local changed = false
    for _, k in ipairs({ "recipeID", "spellID", "created", "createdName", "count" }) do
      if old[k] == nil and info[k] ~= nil then old[k] = info[k]; changed = true end
    end
    if changed then self:Changed() end
    return changed
  end
  local changed = not old or not SameReagents(old.reagents, info.reagents) or old.created ~= info.created
  local entry = {
    recipeID = info.recipeID or (old and old.recipeID), spellID = info.spellID or (old and old.spellID),
    created = info.created or (old and old.created), createdName = info.createdName or (old and old.createdName),
    count = info.count or (old and old.count), reagents = info.reagents or (old and old.reagents),
    enchant = info.enchant or (old and old.enchant) or nil, src = src, t = U.Now(),
  }
  db[key] = entry
  if changed then self:Changed() end
  return changed
end

-- The item the recipe makes (ID and name), with or without details.
function RI:Created(prof, name)
  local info = self:Get(prof, name)
  if info and info.enchant then return nil, nil, true end
  local cname = (info and info.createdName) or ((not RI.IsEnchant(prof, name)) and name or nil)
  local id = info and info.created
  if not id and cname then
    id = ns.Items:GetID(cname) or InstantID(cname)
    if id and info and ns.db.recipeInfo[RI.Key(prof, name)] == info then info.created = id end
  end
  if not cname and id then cname = U.ItemName(id) end
  return id, cname, (not id) and RI.IsEnchant(prof, name)
end

function RI.IsEnchant(prof, name)
  return prof == "Enchanting" and type(name) == "string" and name:find("^Enchant ") ~= nil
end

-- Reagents as { id, name, n }, with item IDs filled in where they're known now (a classic-database
-- ID is shown while the client confirms its name; only confirmed IDs are saved).
function RI:Reagents(prof, name)
  local info = self:Get(prof, name)
  if not info or not info.reagents then return nil, info end
  local out = {}
  for i, r in ipairs(info.reagents) do
    local id = r.id or (r.name and self:ReagentID(r.name))
    out[i] = { id = id, name = r.name or (id and U.ItemName(id)), n = r.n or 1 }
  end
  return out, info
end

---------------------------------------------------------------------------
-- Item slot of what a recipe makes (for grouping)
---------------------------------------------------------------------------
local SLOTS = {
  INVTYPE_HEAD = { 1, "Head" }, INVTYPE_NECK = { 2, "Neck" }, INVTYPE_SHOULDER = { 3, "Shoulder" },
  INVTYPE_CLOAK = { 4, "Back" }, INVTYPE_CHEST = { 5, "Chest" }, INVTYPE_ROBE = { 5, "Chest", "INVTYPE_CHEST" },
  INVTYPE_BODY = { 6, "Shirt" }, INVTYPE_TABARD = { 7, "Tabard" }, INVTYPE_WRIST = { 8, "Wrist" },
  INVTYPE_HAND = { 9, "Hands" }, INVTYPE_WAIST = { 10, "Waist" }, INVTYPE_LEGS = { 11, "Legs" },
  INVTYPE_FEET = { 12, "Feet" }, INVTYPE_FINGER = { 13, "Finger" }, INVTYPE_TRINKET = { 14, "Trinket" },
  INVTYPE_WEAPON = { 15, "One-Hand" }, INVTYPE_WEAPONMAINHAND = { 16, "Main Hand" }, INVTYPE_2HWEAPON = { 17, "Two-Hand" },
  INVTYPE_WEAPONOFFHAND = { 18, "Off Hand" }, INVTYPE_SHIELD = { 19, "Shield" }, INVTYPE_HOLDABLE = { 20, "Held In Off-hand" },
  INVTYPE_RANGED = { 21, "Ranged" }, INVTYPE_RANGEDRIGHT = { 21, "Ranged", "INVTYPE_RANGED" }, INVTYPE_THROWN = { 22, "Thrown" },
  INVTYPE_RELIC = { 23, "Relic" }, INVTYPE_AMMO = { 24, "Ammo" }, INVTYPE_BAG = { 30, "Bag" }, INVTYPE_QUIVER = { 31, "Quiver" },
}
local KINDS = { -- name keywords for consumables the client files under one generic type
  { "Flask", "Flask" }, { "Elixir", "Elixir" }, { "Potion", "Potion" }, { "Draught", "Potion" }, { "Oil", "Oil" },
  { "Bandage", "Bandage" }, { "Smoothie", "Food & Drink" }, { "Scroll", "Scroll" }, { "Bomb", "Explosive" },
  { "Dynamite", "Explosive" }, { "Grenade", "Explosive" }, { "Bag", "Bag" }, { "Pouch", "Bag" }, { "Kit", "Item Enhancement" },
}
local GENERIC = { Consumable = true, Other = true, Miscellaneous = true, Junk = true, ["Trade Goods"] = true, Reagent = true }

-- key, label, order
function RI:Slot(prof, name)
  local id, cname, enchant = self:Created(prof, name)
  if enchant then return "enchant", L["Enchants"], 60 end
  if not id then return "unknown", L["Made item not known yet"], 99 end
  local itemType, subType, equipLoc, classID, subClassID
  if GetInstant then
    local ok, _, t, st, loc, _, cls, sub = pcall(GetInstant, id)
    if ok then itemType, subType, equipLoc, classID, subClassID = t, st, loc, cls, sub end
  end
  if type(equipLoc) == "string" and equipLoc ~= "" and SLOTS[equipLoc] then
    local s = SLOTS[equipLoc]
    local label = (type(_G[s[3] or equipLoc]) == "string" and _G[s[3] or equipLoc]) or s[2]
    return s[3] or equipLoc, label, s[1]
  end
  local generic = GENERIC[subType]
  if not ns.isEnglish and classID then -- the client's type names aren't English: go by class
    generic = (classID == 0 and (subClassID == 0 or subClassID == 8)) or classID == 5 or classID == 7
      or (classID == 15 and (subClassID == 0 or subClassID == 4))
  end
  if type(subType) == "string" and subType ~= "" and not generic then return "type:" .. subType, subType, 40 end
  for _, k in ipairs(KINDS) do -- English names from the built-in data, on every client
    if cname and cname:find(k[1], 1, true) then return "type:" .. k[2], L[k[2]], 41 end
  end
  if type(itemType) == "string" and itemType ~= "" then return "type:" .. itemType, itemType, 50 end
  return "other", L["Other"], 55
end

---------------------------------------------------------------------------
-- Reading details: tooltips, recipe spells, profession window
---------------------------------------------------------------------------
local loggedLines = 0
local function LogLines(label, lines)
  if loggedLines >= 12 then return end
  loggedLines = loggedLines + 1
  ns:Log("D", ("tooltip lines of %s: %s"):format(label, DescribeLines(lines)))
end

-- Store what a recipe tooltip told us. Returns true if it had reagents.
function RI:FromTooltip(prof, name, parsed, recipeID, src)
  if not parsed or (not parsed.reagents and not parsed.createdName) then return false end
  local info = { recipeID = recipeID, reagents = parsed.reagents, enchant = (RI.IsEnchant(prof, name) and not parsed.createdName) or nil }
  if parsed.createdName and (parsed.createdFromLearn or not parsed.incomplete) then info.createdName = parsed.createdName end
  if parsed.reagents then self:Record(prof, name, info, src or "tooltip") end
  return parsed.reagents ~= nil
end

local BASIC = Enum and Enum.CraftingReagentType and Enum.CraftingReagentType.Basic or 1
local ENCHANT = Enum and Enum.TradeskillRecipeType and Enum.TradeskillRecipeType.Enchant or 3

local function SchematicReagents(s)
  local list = {}
  for _, slot in ipairs(s.reagentSlotSchematics or {}) do
    local r = slot.reagents and slot.reagents[1]
    local basic = slot.reagentType == nil or slot.reagentType == BASIC
    if r and r.itemID and basic and slot.required ~= false and not U.IsSecret(r.itemID) then
      list[#list + 1] = { id = r.itemID, name = U.ItemName(r.itemID), n = slot.quantityRequired or 1 }
    end
  end
  return list
end

-- A recipe spell's schematic (C_TradeSkillUI), if the client gives it out for this spell.
function RI:FromSpell(prof, name, spellID, recipeID, src)
  local T = C_TradeSkillUI
  if not (spellID and T and T.GetRecipeSchematic) or U.IsSecret(spellID) then return false end
  local ok, s = pcall(T.GetRecipeSchematic, spellID, false)
  if not ok or type(s) ~= "table" or U.IsSecret(s.name) then return false end
  local sname = type(s.name) == "string" and s.name or ""
  if sname ~= "" and Norm(sname) ~= Norm(name) and not Norm(sname):find(Norm(name), 1, true) then
    return false -- another spell (the "learn" spell, say)
  end
  local reagents = SchematicReagents(s)
  if #reagents == 0 and not s.outputItemID then return false end
  self:Record(prof, name, {
    recipeID = recipeID, spellID = spellID, created = s.outputItemID, count = s.quantityMin,
    reagents = reagents, enchant = (s.recipeType == ENCHANT) or nil,
  }, src or "schematic")
  return true
end

local GetItemSpell = (C_Item and C_Item.GetItemSpell) or GetItemSpell

-- Read one recipe item by ID: its tooltip, and its spell's schematic. Done = callback(hadDetails).
function RI:ReadRecipeItem(prof, name, recipeID, done)
  ns.Items:Load(recipeID, function()
    local got = false
    if GetItemSpell then
      local ok, _, spellID = pcall(GetItemSpell, recipeID)
      if ok and spellID then got = self:FromSpell(prof, name, spellID, recipeID) end
    end
    if C_TooltipInfo and C_TooltipInfo.GetItemByID then
      local ok, data = pcall(C_TooltipInfo.GetItemByID, recipeID)
      if ok and data and data.lines then
        local parsed = RI.ParseTooltip(data.lines, name)
        if parsed.known ~= nil then Vendor:SetKnownFromTooltip(recipeID, prof, name, parsed.known) end
        for _, sid in ipairs(parsed.spellIDs or {}) do
          if not got then got = self:FromSpell(prof, name, sid, recipeID) end
        end
        if not got then
          got = self:FromTooltip(prof, name, parsed, recipeID)
          if not got and not parsed.incomplete then LogLines(RI.Key(prof, name), data.lines) end
        end
        if parsed.incomplete then got = "retry" end
      end
    end
    if done then done(got) end
  end)
end

-- After login: every recipe whose item ID is known but whose details aren't, a few at a time.
local scanRunning
function RI:ScanRecipeItems()
  if scanRunning then return end
  local list = {}
  for _, prof in ipairs(ns.Data.PROFESSIONS) do
    for _, r in ipairs(Vendor:GetRecipes(prof, true)) do
      if r.itemID then
        local info = self:Get(prof, r.name)
        list[#list + 1] = { prof = prof, name = r.name, id = r.itemID, need = not (info and info.reagents) }
      end
    end
  end
  if #list == 0 then return end
  scanRunning = true
  local read, found, retry = 0, 0, {}
  local function Finish()
    scanRunning = false
    ns:Log("I", ("recipe tooltips: %d recipes read, %d with new details, %d still loading"):format(read, found, #retry))
    if not RI.patternTried and not RI.identifying then -- once per session: the cheap pattern guess
      RI.patternTried = true
      RI:GuessByPattern(function(n) if n > 0 then ns:Log("I", ("made items found by the ID pattern: %d"):format(n)); RI:Changed() end end)
    end
    if #retry > 0 then
      ns.After(20, function()
        for _, e in ipairs(retry) do RI:ReadRecipeItem(e.prof, e.name, e.id) end
      end, "recipe tooltip retry")
    end
    RI:Changed()
  end
  for i, e in ipairs(list) do
    ns.After(math.floor((i - 1) / 4) * 0.1, function()
      RI:ReadRecipeItem(e.prof, e.name, e.id, function(got)
        read = read + 1
        if got == "retry" then retry[#retry + 1] = e elseif got and e.need then found = found + 1 end
        if read == #list then Finish() end
      end)
    end, "recipe tooltip")
  end
  ns.After(math.floor(#list / 4) * 0.1 + 15, function() if scanRunning then Finish() end end, "recipe tooltips done")
end

-- What each recipe makes, by item ID. A recipe tooltip names the made item, but its ID is known
-- only once the client has seen that item. Three cheap ways to find it (none sends a server
-- query beyond loading item data):
--   pattern - made items tend to sit a fixed step from their recipe items (recipe ID - 1, say):
--             the steps seen in the pairs we know are tried for the rest;
--   around  - the IDs right next to each recipe still missing its item;
--   by name - the made item's name, once the client has it cached.
-- Every hit is checked by name. /hcraft identify, or "Find made items" on the Recipes tab.
local IDENTIFY_SPAN = 8

function RI:MissingCreated()
  local missing, total, known = {}, 0, 0
  for _, prof in ipairs(ns.Data.PROFESSIONS) do
    for _, r in ipairs(Vendor:GetRecipes(prof, true)) do
      local created, cname, enchant = self:Created(prof, r.name)
      if not enchant then
        total = total + 1
        if created then
          known = known + 1
        elseif r.itemID and cname then
          missing[#missing + 1] = { prof = prof, name = r.name, cname = cname, recipeID = r.itemID }
        end
      end
    end
  end
  return missing, known, total
end

-- Load these item IDs; learn the ones named like a made item we're missing (want[lower name]).
local function LearnNamed(ids, want, label, done)
  local found = 0
  local duration = ns.Items.Spread(ids, 5, function(id)
    ns.Items:Load(id, function(_, name)
      local key = type(name) == "string" and not U.IsSecret(name) and name:lower()
      local cname = key and want[key]
      if cname then
        want[key] = nil
        ns.Items:Learn(cname, id, label)
        found = found + 1
      end
    end)
  end, label)
  ns.After(duration + 6, function() if done then done(found, #ids) end end, label .. " done")
  return #ids
end

local function Wanted(missing)
  local want = {}
  for _, m in ipairs(missing) do want[m.cname:lower()] = m.cname end
  return want
end

-- The steps (made item ID - recipe ID) seen in the pairs we know, most common first.
function RI:Steps()
  local byProf, all = {}, {}
  for _, prof in ipairs(ns.Data.PROFESSIONS) do
    for _, r in ipairs(Vendor:GetRecipes(prof, true)) do
      local created = r.itemID and self:Created(prof, r.name)
      local d = created and (created - r.itemID)
      if d and d ~= 0 and math.abs(d) <= 200 then
        byProf[prof] = byProf[prof] or {}
        byProf[prof][d] = (byProf[prof][d] or 0) + 1
        all[d] = (all[d] or 0) + 1
      end
    end
  end
  local function Top(t, n)
    local list = {}
    for d, c in pairs(t) do list[#list + 1] = { d = d, c = c } end
    table.sort(list, function(a, b) if a.c ~= b.c then return a.c > b.c end return math.abs(a.d) < math.abs(b.d) end)
    local out = {}
    for i = 1, math.min(n, #list) do out[i] = list[i].d end
    return out
  end
  local out = {}
  for prof, t in pairs(byProf) do out[prof] = Top(t, 2) end
  return out, Top(all, 3)
end

function RI:GuessByPattern(done)
  local missing = self:MissingCreated()
  local byProf, all = self:Steps()
  local ids, seen = {}, {}
  for _, m in ipairs(missing) do
    local function Try(d)
      local id = m.recipeID + d
      if id > 0 and not seen[id] then seen[id] = true; ids[#ids + 1] = id end
    end
    for _, d in ipairs(byProf[m.prof] or {}) do Try(d) end
    for _, d in ipairs(all) do Try(d) end
  end
  if #ids == 0 then
    if done then done(0, 0) end
    return 0
  end
  return LearnNamed(ids, Wanted(missing), "made item pattern", done)
end

function RI:ReadAround(done)
  local missing = self:MissingCreated()
  local ids, seen = {}, {}
  for _, m in ipairs(missing) do
    for d = -IDENTIFY_SPAN, IDENTIFY_SPAN do
      local id = m.recipeID + d
      if d ~= 0 and id > 0 and not seen[id] then seen[id] = true; ids[#ids + 1] = id end
    end
  end
  if #ids == 0 then
    if done then done(0, 0) end
    return 0
  end
  return LearnNamed(ids, Wanted(missing), "made items around recipes", done)
end

-- All of it, in turn: the recipe tooltips again, the pattern, then the IDs around the rest.
function RI:Identify(done)
  if self.identifying then return false end
  self.identifying = true
  local _, before, total = self:MissingCreated()
  local function Finish(byPattern, around, read)
    self.identifying = false
    local _, now = self:MissingCreated()
    ns:Log("I", ("identify: %d made items by the ID pattern, %d by reading %d IDs around the recipes; %d of %d recipes know what they make (was %d)"):format(
      byPattern, around, read, now, total, before))
    ns:Print(L["%d of %d recipes know what they make%s."]:format(now, total,
      now > before and L[" (%d new)"]:format(now - before) or ""))
    self:Changed()
    if done then done(now, total) end
  end
  self:ScanRecipeItems()
  ns.After(12, function()
    self:GuessByPattern(function(byPattern)
      self:ReadAround(function(around, read) Finish(byPattern, around, read) end)
    end)
  end, "identify")
  ns:Fire("IDENTIFY_STARTED")
  return true
end

ns:AddCommand("identify", L["find what every Merchant's Favor recipe makes (loads item data, about a minute)"], function()
  if RI:Identify() then ns:Print(L["looking up what each recipe makes, about a minute..."]) else ns:Print(L["already looking, give it a minute."]) end
end)

-- The profession window (yours, or one linked in chat): exact item IDs for every recipe it lists.
local tradeQueued
function RI:ReadTradeSkill()
  local T = C_TradeSkillUI
  if not (T and T.GetRecipeInfo and T.GetRecipeSchematic) then return end
  if T.IsTradeSkillReady and not T.IsTradeSkillReady() then return end
  local ids = (T.GetAllRecipeIDs and T.GetAllRecipeIDs()) or (T.GetFilteredRecipeIDs and T.GetFilteredRecipeIDs())
  if type(ids) ~= "table" then return end
  local notMine = (T.IsTradeSkillLinked and T.IsTradeSkillLinked()) or (T.IsTradeSkillGuild and T.IsTradeSkillGuild())
    or (T.IsNPCCrafting and T.IsNPCCrafting())
  local base = T.GetBaseProfessionInfo and T.GetBaseProfessionInfo()
  local profName = base and not U.IsSecret(base.professionName) and base.professionName or nil
  local wanted, bySpell = {}, {} -- by name (English clients) and by recipe spell ID (any language)
  for _, prof in ipairs(ns.Data.PROFESSIONS) do
    if not profName or profName == prof or not ns.Data.RECIPE_PREFIX[profName] then
      for _, r in ipairs(Vendor:GetRecipes(prof, true)) do
        local w = { prof = prof, name = r.name, itemID = r.itemID }
        wanted[Norm(r.name)] = w
        local info = self:Get(prof, r.name)
        local spellID = (info and info.spellID) or r.spellID
        if spellID then bySpell[spellID] = w end
      end
    end
  end
  local listed, read, known = #ids, 0, 0
  for _, recipeID in ipairs(ids) do
    local ok, info = pcall(T.GetRecipeInfo, recipeID)
    local w = bySpell[recipeID] or (ok and info and type(info.name) == "string" and not U.IsSecret(info.name) and wanted[Norm(info.name)])
    if w then
      if self:FromSpell(w.prof, w.name, recipeID, w.itemID, "tradeskill") then read = read + 1 end
      if info.learned and not notMine then
        known = known + 1
        Vendor:SetKnown(w.itemID, w.prof, w.name)
      end
    end
  end
  ns:Log("I", ("profession window %s%s: %d recipes listed, %d Merchant's Favor recipes read, %d of them known"):format(
    tostring(profName or "?"), notMine and " (someone else's)" or "", listed, read, known))
  if read > 0 or known > 0 then self:Changed() end
end

local function QueueTradeSkill()
  if tradeQueued then return end
  tradeQueued = true
  ns.After(1, function()
    tradeQueued = false
    RI:ReadTradeSkill()
  end, "profession window")
end
ns:On("TRADE_SKILL_SHOW", QueueTradeSkill)
ns:On("TRADE_SKILL_LIST_UPDATE", QueueTradeSkill)
ns:On("TRADE_SKILL_DATA_SOURCE_CHANGED", QueueTradeSkill)

-- Recipes, what they make and their reagents, for the AH full scan.
function RI:AddTrackedIDs(set)
  for _, prof in ipairs(ns.Data.PROFESSIONS) do
    for _, r in ipairs(Vendor:GetRecipes(prof, true)) do
      if r.itemID then set[r.itemID] = true end
      local created = self:Created(prof, r.name)
      if created then set[created] = true end
      for _, g in ipairs(self:Reagents(prof, r.name) or {}) do
        if g.id then set[g.id] = true end
      end
    end
  end
end

---------------------------------------------------------------------------
-- Vendor scan
---------------------------------------------------------------------------
local function MerchantItemInfo(i)
  if C_MerchantFrame and C_MerchantFrame.GetItemInfo then
    local info = C_MerchantFrame.GetItemInfo(i)
    if info then return info.name, info.isPurchasable, info.isUsable, info.spellID end
  elseif GetMerchantItemInfo then
    local name, _, _, _, _, isPurchasable, isUsable = GetMerchantItemInfo(i)
    return name, isPurchasable, isUsable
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

local function MerchantLines(i)
  if not (C_TooltipInfo and C_TooltipInfo.GetMerchantItem) then return {} end
  local ok, data = pcall(C_TooltipInfo.GetMerchantItem, i)
  if not ok or not data or not data.lines then return {} end
  return data.lines
end

function Vendor:Scan()
  local npc = UnitName("npc")
  local v = npc and vendorByName[npc]
  if not v or not GetMerchantNumItems then return end
  local items = {}
  local withRep, known, details, logged = 0, 0, 0, 0
  for i = 1, GetMerchantNumItems() do
    local name, isPurchasable, isUsable, spellID = MerchantItemInfo(i)
    local link = GetMerchantItemLink and GetMerchantItemLink(i)
    local itemID = U.ItemIDFromLink(link)
    if name and itemID then
      ns.Items:Learn(name, itemID, "vendor")
      local stripped = StripPrefix(v.prof, name)
      local isRecipe = stripped ~= name
      local lines = MerchantLines(i)
      local tip = RI.ParseTooltip(lines, isRecipe and stripped or nil)
      local entry = {
        itemID = itemID, fullName = name, name = stripped, cost = FavorCost(i),
        rep = tip.rep, skill = tip.skill, known = tip.known or nil,
        purchasable = isPurchasable and true or false, usable = isUsable,
        spellID = (type(spellID) == "number" and not U.IsSecret(spellID)) and spellID or nil,
      }
      items[#items + 1] = entry
      if tip.rep then withRep = withRep + 1 end
      if tip.known then
        known = known + 1
        self:SetKnown(itemID, v.prof, stripped)
      end
      if isRecipe then
        local got = entry.spellID and RI:FromSpell(v.prof, stripped, entry.spellID, itemID)
        for _, sid in ipairs(tip.spellIDs or {}) do
          if not got then got = RI:FromSpell(v.prof, stripped, sid, itemID) end
        end
        if not got then got = RI:FromTooltip(v.prof, stripped, tip, itemID, "vendor") end
        if got then details = details + 1 end
        if logged < 2 then -- a sample of the raw lines, to check the tooltip format in the log
          logged = logged + 1
          LogLines(name .. " (vendor, spell " .. tostring(entry.spellID) .. ", usable " .. tostring(isUsable) .. ")", lines)
        end
      end
    end
  end
  if #items == 0 then return end
  ns.db.vendors[v.side] = ns.db.vendors[v.side] or {}
  ns.db.vendors[v.side][v.prof] = { t = U.Now(), npc = npc, items = items }
  local withCost = 0
  for _, it in ipairs(items) do if it.cost then withCost = withCost + 1 end end
  ns:Log("I", ("vendor scan: %s (%s) - %d items, %d with a Favor cost, %d with a reputation requirement, %d already known, %d with reagents read"):format(
    tostring(npc), v.prof, #items, withCost, withRep, known, details))
  RI:Changed()
end

---------------------------------------------------------------------------
-- Recipe lists
---------------------------------------------------------------------------
local function IsRecipeEntry(prof, it)
  local prefix = ns.Data.RECIPE_PREFIX[prof]
  return it.fullName and prefix and U.StartsWith(it.fullName, prefix) and (it.cost or 0) > 0
end

-- Recipes for a profession: your own vendor scan (any side; the lists are the same), else the
-- built-in scan, else the guide. Each entry:
--   { name, fullName, itemID, cost, rep, repGuess, skill, level, known, source, scanned, spellID }
-- Returns entries, the scan used (nil = guide), and "vendor" | "builtin" | "guide".
function Vendor:GetRecipes(prof, light)
  local side = U.PlayerSide()
  local scan = (side and ns.db.vendors[side] and ns.db.vendors[side][prof])
  if not scan then
    for _, sideData in pairs(ns.db.vendors) do
      if sideData[prof] then scan = sideData[prof]; break end
    end
  end
  local source = "vendor"
  if not scan and ns.Data.RecipeVendorScan and ns.Data.RecipeVendorScan[prof] then
    scan, source = ns.Data.RecipeVendorScan[prof], "builtin"
  end
  local prefix = ns.Data.RECIPE_PREFIX[prof] or ""
  local out = {}
  local seeds = {}
  for _, r in ipairs(ns.Data.Recipes) do
    if r.prof == prof then seeds[Norm(r.name)] = r end
  end
  if scan then
    for _, it in ipairs(scan.items or {}) do
      if IsRecipeEntry(prof, it) then
        local seed = seeds[Norm(it.name)]
        local rep, guess = it.rep, nil
        if not rep and seed then rep = seed.rep end
        if not rep then rep, guess = GATE_BY_COST[it.cost or 0], true end
        out[#out + 1] = {
          name = it.name, fullName = it.fullName, itemID = it.itemID, cost = it.cost or (seed and seed.cost),
          rep = rep or "Neutral", repGuess = guess or (rep == nil) or nil,
          skill = it.skill or (seed and seed.skill), level = seed and seed.level, spellID = it.spellID,
          repSource = it.rep and "vendor" or (seed and "guide") or "price",
          known = (not light) and self:IsRecipeKnown(it.itemID, prof, it.name) or false, source = source, scanned = scan.t,
        }
      end
    end
  else
    for _, r in ipairs(ns.Data.Recipes) do
      if r.prof == prof then
        local fullName = prefix .. r.name
        local id = ns.Items:GetID(fullName)
        out[#out + 1] = {
          name = r.name, fullName = fullName, itemID = id, cost = r.cost, rep = r.rep,
          skill = r.skill, level = r.level, repSource = "guide",
          known = (not light) and self:IsRecipeKnown(id, prof, r.name) or false, source = "guide",
        }
      end
    end
  end
  return out, scan, scan and source or "guide"
end

---------------------------------------------------------------------------
-- Known recipes (per character): vendor and item tooltips ("Already known"), profession window
---------------------------------------------------------------------------
local tooltipChecked = {} -- [recipeItemID] = true/false this session

local function CharKnown()
  local key = U.CharacterKey()
  ns.db.recipeKnown[key] = ns.db.recipeKnown[key] or {}
  return ns.db.recipeKnown[key]
end

function Vendor:SetKnown(recipeItemID, prof, name)
  local t = CharKnown()
  if recipeItemID then t[recipeItemID] = true end
  if prof and name then t[RI.Key(prof, name)] = true end
end

function Vendor:SetKnownFromTooltip(recipeItemID, prof, name, isKnown)
  tooltipChecked[recipeItemID] = isKnown and true or false
  if isKnown then self:SetKnown(recipeItemID, prof, name) end
end

-- Does this character know the recipe? Saved results, then (once a session) the item tooltip.
function Vendor:IsRecipeKnown(recipeItemID, prof, name)
  local known = ns.db.recipeKnown[U.CharacterKey()]
  if known and ((recipeItemID and known[recipeItemID]) or (prof and name and known[RI.Key(prof, name)])) then return true end
  if not recipeItemID then return false end
  local checked = tooltipChecked[recipeItemID]
  if checked ~= nil then return checked end
  if C_TooltipInfo and C_TooltipInfo.GetItemByID and U.ItemName(recipeItemID) then
    local ok, data = pcall(C_TooltipInfo.GetItemByID, recipeItemID)
    if ok and data and data.lines then
      local isKnown = false
      for _, line in ipairs(data.lines) do
        if line.leftText == KNOWN_TEXT then isKnown = true break end
      end
      self:SetKnownFromTooltip(recipeItemID, prof, name, isKnown)
      return isKnown
    end
  end
  return false
end

local function Relearned()
  wipe(tooltipChecked)
  RI:Changed()
end
ns:On("NEW_RECIPE_LEARNED", Relearned)
ns:On("SKILL_LINES_CHANGED", Relearned)

---------------------------------------------------------------------------
-- Events, hooks, commands
---------------------------------------------------------------------------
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

ns:Subscribe("LOGIN", function()
  ns.After(25, function() RI:ScanRecipeItems() end, "recipe tooltips")
end)

-- Recipe items shown anywhere (bags, AH, chat links) tell us their details for free.
local recipeByItem
local function RecipeForItem(itemID)
  if not recipeByItem then
    recipeByItem = {}
    for _, prof in ipairs(ns.Data.PROFESSIONS) do
      for _, r in ipairs(Vendor:GetRecipes(prof, true)) do
        if r.itemID then recipeByItem[r.itemID] = { prof = prof, name = r.name } end
      end
    end
  end
  return recipeByItem[itemID]
end
ns:Subscribe("RECIPES_UPDATED", function() recipeByItem = nil end)
ns:Subscribe("ITEM_ID_LEARNED", function() recipeByItem = nil end)

if TooltipDataProcessor and TooltipDataProcessor.AddTooltipPostCall and Enum and Enum.TooltipDataType then
  TooltipDataProcessor.AddTooltipPostCall(Enum.TooltipDataType.Item, function(_, data)
    ns.Call("recipe tooltip", function()
      local id = data and data.id
      if type(id) ~= "number" or U.IsSecret(id) or not data.lines then return end
      local r = RecipeForItem(id)
      if not r then return end
      local info = RI:Get(r.prof, r.name)
      if info and info.reagents and (RANK[info.src] or 0) >= RANK.tooltip and Fresh(info) then return end
      RI:FromTooltip(r.prof, r.name, RI.ParseTooltip(data.lines, r.name), id)
    end)
  end)
end

ns:AddCommand("tip", L["write an item's tooltip lines to the log: /hcraft tip <itemID>"], function(rest)
  local id = tonumber(rest)
  if not id then ns:Print(L["usage: /hcraft tip <itemID>"]); return end
  ns.Items:Load(id, function()
    local ok, data = pcall(C_TooltipInfo.GetItemByID, id)
    if ok and data then
      loggedLines = 0
      LogLines("item " .. id, data.lines)
      ns:Print(L["tooltip lines written to the log (/hcraft save writes it to disk)."])
    end
  end)
end)

ns:AddDiagnostic("vendors", function()
  local parts = {}
  for side, profs in pairs(ns.db.vendors) do
    for prof, rec in pairs(profs) do
      parts[#parts + 1] = ("%s %s: %d items from %s, %s"):format(side, prof, #(rec.items or {}), tostring(rec.npc), U.Ago(rec.t))
    end
  end
  table.sort(parts)
  local built = U.Count(ns.Data.RecipeVendorScan or {})
  ns:Log("I", "vendor scans: " .. (#parts > 0 and table.concat(parts, "; ") or "none yet")
    .. (" | built-in lists: %d (client build %s)"):format(built, tostring(ns.Data.RecipeBuild)))
  local bySrc, total, withReagents = {}, 0, 0
  for _, prof in ipairs(ns.Data.PROFESSIONS) do
    for _, r in ipairs(Vendor:GetRecipes(prof, true)) do
      total = total + 1
      local info = RI:Get(prof, r.name)
      if info and info.reagents then
        withReagents = withReagents + 1
        local src = ns.db.recipeInfo[RI.Key(prof, r.name)] == info and info.src or "builtin"
        bySrc[src] = (bySrc[src] or 0) + 1
      end
    end
  end
  local srcText = {}
  for src, n in pairs(bySrc) do srcText[#srcText + 1] = src .. " " .. n end
  table.sort(srcText)
  ns:Log("I", ("recipe details: %d of %d recipes have reagents (%s)"):format(withReagents, total, table.concat(srcText, ", ")))
end)
