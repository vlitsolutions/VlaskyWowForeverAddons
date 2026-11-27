-- Item ID registry. Known IDs come from Data/Items.lua and Data/Writs.lua; everything else
-- (crafted writ items, recipes, typed crates, coin pouches) is learned by name in game from
-- bags, the auction house scan, vendors and quest rewards, then saved account-wide.
local _, ns = ...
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

-- Offer any (name, itemID) pair seen in game; it's kept only if we track that name.
function Items:Offer(name, itemID, source)
  if name and itemID and trackedNames[name] and not staticIDs[name] then
    return self:Learn(name, itemID, source)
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

  -- Writ items are known by ID; their required items and recipes are learned by name.
  for _, writ in ipairs(ns.Data.Writs) do
    if writ.name then
      AddStatic(ns.Data.WRIT_PREFIX .. writ.name, writ.itemID)
    else
      nameByID[writ.itemID] = nil
    end
  end

  for _, crate in ipairs(ns.Data.Crates) do
    self:Track(crate.name)
    for _, opt in ipairs(crate.options) do self:Track(opt.name) end
  end

  for _, recipe in ipairs(ns.Data.Recipes) do
    self:Track(ns.Data.RECIPE_PREFIX[recipe.prof] .. recipe.name)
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
-- /vcomm validate: compare static IDs with the item names the client reports
---------------------------------------------------------------------------
ns:AddCommand("validate", "check built-in item IDs against item names (English client)", function()
  local total, done, bad = 0, 0, {}
  local list = {}
  for name, id in pairs(staticIDs) do list[#list + 1] = { name = name, id = id } end
  total = #list
  ns:Print(("checking %d item IDs..."):format(total))
  local function finish()
    if #bad == 0 then
      ns:Print("all item IDs match their names.")
    else
      ns:Print(("%d mismatches:"):format(#bad))
      for _, b in ipairs(bad) do print(("  %d: expected %q, got %q"):format(b.id, b.name, b.got or "?")) end
    end
  end
  for _, entry in ipairs(list) do
    Items:Load(entry.id, function(_, gotName)
      done = done + 1
      if gotName ~= entry.name then bad[#bad + 1] = { id = entry.id, name = entry.name, got = gotName } end
      if done == total then finish() end
    end)
  end
  ns.After(10, function()
    if done < total then
      ns:Print(("%d of %d items didn't load (invalid IDs?)"):format(total - done, total))
      finish()
    end
  end)
end)
