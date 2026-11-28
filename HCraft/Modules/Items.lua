-- Item ID registry. Known IDs come from Data/Items.lua and Data/Writs.lua; everything else
-- (crafted writ items, recipes, typed crates, coin pouches) is learned by name in game from
-- bags, the auction house scan, vendors and quest rewards, then saved account-wide.
local _, ns = ...
local L = ns.L
local U = ns.U

local Items = {}
ns.Items = Items

local staticIDs = {}   -- [name] = itemID
local trackedNames = {} -- [name] = true: names we want an item ID for
local nameByID = {}    -- [itemID] = name we expect
local pendingLoads = {} -- [itemID] = true while waiting for ITEM_DATA_LOAD_RESULT

function Items:Track(name)
  if name and name ~= "" then trackedNames[name] = true end
end

function Items:IsTracked(name)
  return name ~= nil and trackedNames[name] == true
end

-- Returns the item ID for an exact item name, or nil if not known yet.
function Items:GetID(name)
  if not name then return nil end
  local id = staticIDs[name]
  if id then return id end
  local learned = ns.db and ns.db.items[name]
  return learned
end

-- Every name with a known ID, built in and learned: fn(name, itemID).
function Items:EachKnown(fn)
  for name, id in pairs(staticIDs) do fn(name, id) end
  for name, id in pairs(ns.db and ns.db.items or {}) do
    if staticIDs[name] == nil then fn(name, id) end
  end
end

function Items:GetExpectedName(itemID)
  return nameByID[itemID]
end

-- Remember an item ID for a name. Returns true if it was new.
function Items:Learn(name, itemID, source)
  if not name or not itemID or name == "" then return false end
  if staticIDs[name] == itemID then return false end
  local db = ns.db and ns.db.items
  if not db or db[name] == itemID then return false end
  db[name] = itemID
  nameByID[itemID] = nameByID[itemID] or name
  ns:Debug("learned", name, itemID, source or "")
  ns:Fire("ITEM_ID_LEARNED", name, itemID, source)
  return true
end

-- "Wild Leather Helmet of the Monkey" -> "Wild Leather Helmet": random-suffix gear keeps the
-- base item's ID, so a suffixed name (AH, chat links) identifies the base item. Returns the base
-- name if it's one we track.
function Items:BaseName(name)
  if type(name) ~= "string" then return nil end
  local pos, last = 1, nil
  while true do
    local s = name:find(" of ", pos, true)
    if not s then break end
    last, pos = s, s + 1
  end
  local first = name:find(" of ", 1, true)
  for _, cut in ipairs({ last, first }) do
    local base = cut and name:sub(1, cut - 1)
    if base and base ~= "" and trackedNames[base] then return base end
  end
  return nil
end

-- Only weapons and armour come with random suffixes.
local GetInstant = (C_Item and C_Item.GetItemInfoInstant) or GetItemInfoInstant
local function IsGear(itemID)
  if not GetInstant then return true end
  local ok, _, _, _, _, _, classID = pcall(GetInstant, itemID)
  return not ok or classID == nil or classID == 2 or classID == 4
end

-- Offer any (name, itemID) pair seen in game; it's kept only if we track that name.
function Items:Offer(name, itemID, source)
  if not name or not itemID then return false end
  if trackedNames[name] then
    if staticIDs[name] then return false end
    return self:Learn(name, itemID, source)
  end
  local base = self:BaseName(name)
  if base and (staticIDs[base] == nil or staticIDs[base] == itemID) and IsGear(itemID) then
    if ns.db and ns.db.suffixItems and not ns.db.suffixItems[itemID] then
      ns.db.suffixItems[itemID] = true
      ns:Log("I", ("%s has random suffixes (seen as %s): the AH is searched by name for it"):format(base, name))
    end
    if staticIDs[base] then return false end
    return self:Learn(base, itemID, source)
  end
  return false
end

-- Load item data and call back when the name is known (callback gets itemID, name).
local loadCallbacks = {}
function Items:Load(itemID, callback)
  if not itemID then return end
  local name = U.ItemName(itemID)
  if name then
    if callback then callback(itemID, name) end
    return
  end
  if callback then
    local list = loadCallbacks[itemID]
    if not list then list = {}; loadCallbacks[itemID] = list end
    list[#list + 1] = callback
  end
  if not pendingLoads[itemID] then
    pendingLoads[itemID] = true
    U.RequestItem(itemID)
  end
end

ns:On("ITEM_DATA_LOAD_RESULT", function(_, itemID, success)
  if not pendingLoads[itemID] then return end
  pendingLoads[itemID] = nil
  local list = loadCallbacks[itemID]
  loadCallbacks[itemID] = nil
  if not success then return end
  local name = U.ItemName(itemID)
  if not name then return end
  Items:Offer(name, itemID, "itemdata")
  if list then
    for _, fn in ipairs(list) do ns.Call("item loaded", fn, itemID, name) end
  end
  ns:Fire("ITEM_LOADED", itemID, name)
end)

---------------------------------------------------------------------------
-- Build the registry from data files
---------------------------------------------------------------------------
local function AddStatic(name, id)
  staticIDs[name] = id
  nameByID[id] = name
  trackedNames[name] = true
end

function Items:Build()
  for name, id in pairs(ns.Data.ItemIDs) do AddStatic(name, id) end
  for name, id in pairs(ns.Data.BakedItemIDs or {}) do -- confirmed by the client in an earlier scan
    if not staticIDs[name] then AddStatic(name, id) end
  end

  -- Writ items are known by ID, and so are the items they ask for (Data/Writs.lua).
  local wanted = ns.Data.WritItemIDs or {}
  for _, writ in ipairs(ns.Data.Writs) do
    if writ.name then
      AddStatic(ns.Data.WRIT_PREFIX .. writ.name, writ.itemID)
      local id = wanted[writ.itemID]
      if id and not staticIDs[writ.name] then AddStatic(writ.name, id) end
    else
      nameByID[writ.itemID] = nil
    end
  end

  for _, crate in ipairs(ns.Data.Crates) do
    self:Track(crate.name)
    for _, opt in ipairs(crate.options) do self:Track(opt.name) end
  end

  -- Merchant's Favor recipes and what they make (enchants make no item)
  local function Recipe(prof, name, fullName)
    self:Track(fullName or (ns.Data.RECIPE_PREFIX[prof] .. name))
    if not (prof == "Enchanting" and name:find("^Enchant ")) then self:Track(name) end
  end
  for _, recipe in ipairs(ns.Data.Recipes) do Recipe(recipe.prof, recipe.name) end
  for prof, scan in pairs(ns.Data.RecipeVendorScan or {}) do
    for _, it in ipairs(scan.items or {}) do
      if it.name and it.fullName and it.name ~= it.fullName then Recipe(prof, it.name, it.fullName) end
    end
  end
  for _, info in pairs(ns.Data.RecipeDetails or {}) do
    if info.createdName then self:Track(info.createdName) end
  end
end

ns:Subscribe("DB_READY", function() Items:Build() end)

-- Called by Writs once a writ's required item name is known.
function Items:TrackWritItem(writ)
  if not writ.name then return end
  self:Track(writ.name)
  local prefix = ns.Data.RECIPE_PREFIX[writ.prof]
  if prefix then self:Track(prefix .. writ.name) end
end

---------------------------------------------------------------------------
-- /hcraft validate: compare static IDs with the item names the client reports
---------------------------------------------------------------------------
ns:AddCommand("validate", L["check built-in item IDs against item names (English client)"], function()
  local total, done, bad = 0, 0, {}
  local list = {}
  for name, id in pairs(staticIDs) do list[#list + 1] = { name = name, id = id } end
  total = #list
  ns:Print((L["checking %d item IDs..."]):format(total))
  local function finish()
    if #bad == 0 then
      ns:Print(ns.isEnglish and L["all item IDs match their names."] or L["all item IDs exist (names are only compared on an English client)."])
    else
      ns:Print((L["%d mismatches:"]):format(#bad))
      for _, b in ipairs(bad) do print((L["  %d: expected %q, got %q"]):format(b.id, b.name, b.got or "?")) end
    end
  end
  for _, entry in ipairs(list) do
    Items:Load(entry.id, function(_, gotName)
      done = done + 1
      if gotName ~= entry.name and (ns.isEnglish or not gotName) then bad[#bad + 1] = { id = entry.id, name = entry.name, got = gotName } end
      if done == total then finish() end
    end)
  end
  ns.After(10, function()
    if done < total then
      ns:Print((L["%d of %d items didn't load (invalid IDs?)"]):format(total - done, total))
      finish()
    end
  end)
end)

---------------------------------------------------------------------------
-- Finding missing item IDs in game.
-- Candidates (Data/Items.lua) are used only once the client reports the expected name for the ID.
-- The ID ranges where Forever's new items live are read once per client build to find typed and
-- sealed crates and renamed crafted items. Requests are spread out, a few every 0.1 s.
---------------------------------------------------------------------------
local function Spread(list, perStep, fn, where)
  for i, entry in ipairs(list) do
    ns.After(math.floor((i - 1) / perStep) * 0.1, function() fn(entry) end, where)
  end
  return math.floor(#list / perStep) * 0.1
end
Items.Spread = Spread

function Items:VerifyCandidates()
  local list = {}
  for _, source in ipairs({ ns.Data.ItemCandidates or {}, ns.Data.ApiItemCandidates or {} }) do
    for name, ids in pairs(source) do
      if not self:GetID(name) then
        if type(ids) == "number" then ids = { ids } end
        for _, id in ipairs(ids) do list[#list + 1] = { name = name, id = id } end
      end
    end
  end
  if #list == 0 then return end
  local confirmed, rejected = 0, {}
  local duration = Spread(list, 10, function(c)
    self:Load(c.id, function(id, gotName)
      if self:GetID(c.name) then return end
      if gotName == c.name or (type(gotName) == "string" and gotName:lower() == c.name:lower()) then
        self:Learn(c.name, id, "candidate")
        confirmed = confirmed + 1
      else
        rejected[#rejected + 1] = ("%s (%d is '%s')"):format(c.name, id, tostring(gotName))
      end
    end)
  end, "item candidate")
  ns.After(duration + 8, function()
    ns:Log("I", ("item ID candidates: %d checked, %d confirmed, %d rejected"):format(#list, confirmed, #rejected))
    if #rejected > 0 then ns:Log("I", "  rejected: " .. table.concat(rejected, ", ")) end
    ns:Fire("ITEM_ID_LEARNED")
  end, "item candidate summary")
end

function Items:DiscoverRanges(force)
  local _, build = GetBuildInfo()
  local key = tostring(build) .. ":" .. tostring(ns.Data.ITEM_SCAN_VERSION or 1)
  if ns.db.itemScan == key and not force then return end
  local ids, seen = {}, {}
  local function Add(id)
    if id and id > 0 and not seen[id] and not nameByID[id] then
      seen[id] = true
      ids[#ids + 1] = id
    end
  end
  for _, r in ipairs(ns.Data.ItemScanRanges or {}) do
    for id = r[1], r[2] do Add(id) end
  end
  -- what a Merchant's Favor recipe makes sits right next to the recipe item
  local function Near(scan)
    for _, it in ipairs(scan and scan.items or {}) do
      if it.itemID then for d = -4, 4 do Add(it.itemID + d) end end
    end
  end
  for _, scan in pairs(ns.Data.RecipeVendorScan or {}) do Near(scan) end
  for _, profs in pairs(ns.db.vendors or {}) do
    for _, scan in pairs(profs) do Near(scan) end
  end
  local learned = 0
  local duration = Spread(ids, 5, function(id)
    self:Load(id, function(_, name)
      local crate, kind = ns.Crates and ns.Crates:FromItemName(name)
      if crate and kind == "sealed" then
        if self:Learn(name, id, "scan") then learned = learned + 1 end
      elseif self:Offer(name, id, "scan") then
        learned = learned + 1
      end
    end)
  end, "item scan")
  ns.After(duration + 8, function()
    ns.db.itemScan = key
    ns:Log("I", ("item ID scan: %d IDs read, %d new item IDs learned"):format(#ids, learned))
    ns:Fire("ITEM_ID_LEARNED")
  end, "item scan summary")
end

ns:Subscribe("LOGIN", function()
  ns.After(8, function() Items:VerifyCandidates() end, "item candidates")
  ns.After(15, function() Items:DiscoverRanges() end, "item scan")
end)

ns:AddDiagnostic("items", function()
  local missing = {}
  for _, writ in ipairs(ns.Writs:All()) do
    if writ.name and not Items:GetID(writ.name) then missing[#missing + 1] = writ.name end
  end
  local crates = {}
  for _, c in ipairs(ns.Data.Crates) do
    if not Items:GetID(c.name) then crates[#crates + 1] = c.short end
  end
  ns:Log("I", ("item IDs: %d learned | writ items without an ID (%d): %s"):format(U.Count(ns.db.items), #missing, table.concat(missing, ", ")))
  ns:Log("I", ("crates without an ID (%d): %s"):format(#crates, table.concat(crates, ", ")))
end)
