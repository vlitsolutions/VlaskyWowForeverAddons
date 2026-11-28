-- Bag scanning: item counts, writs and crates you carry, and learning item IDs by name.
local _, ns = ...
local U = ns.U

local Inventory = {}
ns.Inventory = Inventory

local GetItemCount = (C_Item and C_Item.GetItemCount) or GetItemCount
local Container = C_Container

local bagCounts = {}     -- [itemID] = count in bags
local crateState = {}    -- [crateKey] = { unfilled = n, sealed = n, progress = { [optionIndex] = have } }
local unreadCrates = 0
local writCounts = {}    -- [writItemID] = count
local sealedWrits = {}   -- [itemID] = count

function Inventory:BagCount(itemID)
  return itemID and bagCounts[itemID] or 0
end

-- Count including the bank when enabled (the bank is only known after you've opened it).
function Inventory:Count(itemID)
  if not itemID then return 0 end
  if GetItemCount then
    local includeBank = ns.db and ns.db.settings.includeBank
    local n = GetItemCount(itemID, includeBank and true or false)
    if n then return n end
  end
  return bagCounts[itemID] or 0
end

function Inventory:CountByName(name)
  return self:Count(ns.Items:GetID(name))
end

function Inventory:GetCrateState(key)
  return crateState[key]
end

function Inventory:GetUnreadCrates()
  return unreadCrates
end

function Inventory:GetWritCount(writItemID)
  return writCounts[writItemID] or 0
end

function Inventory:GetWritCounts()
  return writCounts
end

function Inventory:GetSealedWritCount(itemID)
  return sealedWrits[itemID] or 0
end

local function LinkName(link)
  return type(link) == "string" and link:match("%[(.-)%]") or nil
end

-- Read a partially filled crate's tooltip for progress like "Copper Bar: 12/20".
local function ReadCrateProgress(bag, slot, crate, state)
  if not (C_TooltipInfo and C_TooltipInfo.GetBagItem) then return end
  local ok, data = pcall(C_TooltipInfo.GetBagItem, bag, slot)
  if not ok or not data or not data.lines then return end
  for _, line in ipairs(data.lines) do
    local text = line.leftText
    if type(text) == "string" and not U.IsSecret(text) then
      for i, opt in ipairs(crate.options) do
        local localName = not ns.isEnglish and U.LocalItemName(ns.Items:GetID(opt.name), nil) -- the line is in the client's language
        if text:find(opt.name, 1, true) or (localName and text:find(localName, 1, true)) then
          local have = text:match("(%d+)%s*/%s*%d+")
          if have then
            local n = tonumber(have)
            if n and n > (state.progress[i] or 0) then state.progress[i] = n end
          end
        end
      end
    end
  end
end

local scanning = false
function Inventory:Scan()
  if scanning or not Container then return end
  scanning = true
  wipe(bagCounts)
  wipe(writCounts)
  wipe(sealedWrits)
  for key in pairs(crateState) do crateState[key] = nil end
  unreadCrates = 0

  local lastBag = NUM_TOTAL_EQUIPPED_BAG_SLOTS or NUM_BAG_SLOTS or 4
  for bag = 0, lastBag do
    local slots = Container.GetContainerNumSlots(bag) or 0
    for slot = 1, slots do
      local info = Container.GetContainerItemInfo(bag, slot)
      local itemID = info and info.itemID
      if itemID then
        local count = info.stackCount or 1
        bagCounts[itemID] = (bagCounts[itemID] or 0) + count
        local name = U.ItemName(itemID) or LinkName(info.hyperlink)
        if name then
          ns.Items:Offer(name, itemID, "bags")
          -- Writs
          if ns.Writs and ns.Writs:IsWritItem(itemID, name) then
            writCounts[itemID] = (writCounts[itemID] or 0) + count
            if Container.GetContainerItemQuestInfo then
              local q = Container.GetContainerItemQuestInfo(bag, slot)
              if q and q.questID then ns.Writs:LearnQuestID(itemID, q.questID) end
            end
          end
        else
          ns.Items:Load(itemID) -- name arrives later; next scan picks it up
        end
        -- Crates: by item ID in any client language, by the English name until the ID is known
        local crate, kind = ns.Crates:FromItem(itemID, name)
        if kind == "unread" then
          unreadCrates = unreadCrates + count
          if name and ns.isEnglish then ns.Items:Learn(name, itemID, "bags") end
        elseif crate then
          local state = crateState[crate.key] or { unfilled = 0, sealed = 0, progress = {} }
          crateState[crate.key] = state
          if kind == "sealed" then
            state.sealed = state.sealed + count
            if name and ns.isEnglish then ns.Items:Learn(name, itemID, "bags") end
          else
            state.unfilled = state.unfilled + count
            ReadCrateProgress(bag, slot, crate, state)
          end
        end
      end
    end
  end
  for _, sw in ipairs(ns.Data.SEALED_WRITS) do
    sealedWrits[sw.itemID] = bagCounts[sw.itemID] or 0
  end
  scanning = false
  ns:Fire("INVENTORY_UPDATED")
end

-- Bag events come in bursts; scan once things settle.
local scanQueued = false
function Inventory:QueueScan(delay)
  if scanQueued then return end
  scanQueued = true
  ns.After(delay or 0.3, function()
    scanQueued = false
    Inventory:Scan()
  end)
end

ns:Subscribe("LOGIN", function() Inventory:QueueScan(2) end)
ns:On("BAG_UPDATE_DELAYED", function() Inventory:QueueScan() end)
ns:On("PLAYERBANKSLOTS_CHANGED", function() Inventory:QueueScan() end)
ns:On("BANKFRAME_OPENED", function() Inventory:QueueScan() end)
ns:Subscribe("ITEM_LOADED", function() Inventory:QueueScan(1) end)
