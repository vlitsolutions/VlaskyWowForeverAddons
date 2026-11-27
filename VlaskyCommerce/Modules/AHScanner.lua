-- Auction house scanning (modern C_AuctionHouse, which Forever uses).
--
-- Full scan: C_AuctionHouse.ReplicateItems() reads every auction once; Blizzard allows it once
-- every 15 minutes per account. We keep only the items this addon cares about.
-- Refresh: C_AuctionHouse.SendSearchQuery() per item (max 100 queries/minute) for up-to-date
-- listings before you buy. Queries go out one at a time, respect the throttle, time out and
-- retry, and stop when the auction house closes.
--
-- Prices are information only: the addon never buys. Listings can sell or change at any time,
-- so every price shows when it was read.
local ADDON, ns = ...
local U = ns.U

local AH = {}
ns.AH = AH

local FULL_SCAN_COOLDOWN = 15 * 60
local SEARCH_TIMEOUT = 8      -- seconds without an answer before retrying
local SEARCH_RETRIES = 2
local MIN_INTERVAL = 0.7      -- stay well under 100 queries per minute
local BATCH = 1500            -- replicate entries read per frame
local MAX_NAME_LOADS = 4000   -- items loaded by ID to discover names during a full scan

local isOpen = false
local paused = true           -- targeted searches only run while one of our AH tabs is shown
local state = "idle"          -- idle | replicating | processing
local queue, queued = {}, {}
local current, lastSend = nil, 0
local manualMode = false      -- set if the client demands a click for every search
local replicateTimer
local statusText = ""

local function C() return C_AuctionHouse end

function AH:IsOpen() return isOpen end
function AH:IsBusy() return state ~= "idle" or current ~= nil or #queue > 0 end
function AH:GetStatus() return statusText end
function AH:IsManualMode() return manualMode end
function AH:QueueLength() return #queue + (current and 1 or 0) end

-- quiet = progress text that changes every few frames; it isn't written to the log.
function AH:SetStatus(text, quiet)
  statusText = text or ""
  if statusText ~= "" and not quiet then ns:Log("AH", statusText) end
  ns:Fire("AH_STATUS", statusText)
end

function AH:FullScanCooldown()
  local last = ns.Pricing:LastFullScan()
  if not last then return 0 end
  return math.max(0, FULL_SCAN_COOLDOWN - (U.Now() - last))
end

---------------------------------------------------------------------------
-- Which items matter
---------------------------------------------------------------------------
function AH:TrackedIDs()
  local set = {}
  for _, id in pairs(ns.Data.ItemIDs) do set[id] = true end
  for _, writ in ipairs(ns.Writs:All()) do
    set[writ.itemID] = true
    if writ.name then
      local id = ns.Items:GetID(writ.name)
      if id then set[id] = true end
      local prefix = ns.Data.RECIPE_PREFIX[writ.prof]
      local rid = prefix and ns.Items:GetID(prefix .. writ.name)
      if rid then set[rid] = true end
    end
  end
  for _, crate in ipairs(ns.Data.Crates) do
    local id = ns.Items:GetID(crate.name)
    if id then set[id] = true end
  end
  return set
end

---------------------------------------------------------------------------
-- Full scan
---------------------------------------------------------------------------
local function Add(map, itemID, unit, qty)
  local list = map[itemID]
  if not list then list = {}; map[itemID] = list end
  list[#list + 1] = { unit = unit, qty = qty }
end

function AH:StartFullScan()
  if not isOpen or not C() then return false, "Open the auction house first." end
  if state ~= "idle" then return false, "A full scan is already running." end
  local wait = self:FullScanCooldown()
  if wait > 0 then
    return false, ("Blizzard allows one full scan every 15 minutes: next in %s."):format(U.Duration(wait))
  end
  state = "replicating"
  self:SetStatus("Full scan requested, waiting for the auction house...")
  C().ReplicateItems()
  if replicateTimer then replicateTimer:Cancel() end
  replicateTimer = ns.NewTimer(60, function()
    if state == "replicating" then
      state = "idle"
      AH:SetStatus("The auction house didn't answer the full scan. It may be on cooldown from another addon; try again later.")
    end
  end)
  return true
end

local function FinishFullScan(listings, unknown, tracked, total)
  local P = ns.Pricing
  local stored, listed = 0, 0
  for itemID in pairs(tracked) do
    P:Store(itemID, listings[itemID] or {}, "full") -- not in the scan = none listed
    stored = stored + 1
    if listings[itemID] then listed = listed + 1 end
  end
  ns.db.lastFullScan[U.HouseKey()] = U.Now()
  state = "idle"
  AH:SetStatus(("Full scan done: %d tracked items priced."):format(stored))
  ns:Fire("PRICES_UPDATED")

  -- Items without cached names: load a batch to find writ items, recipes and crates we
  -- don't have IDs for yet.
  local unknownCount = U.Count(unknown)
  ns:Log("AH", ("full scan: %d auctions read, %d tracked items (%d listed, %d not listed), %d items without a cached name (loading up to %d)"):format(
    total or 0, stored, listed, stored - listed, unknownCount, MAX_NAME_LOADS))
  local loads = 0
  for itemID, list in pairs(unknown) do
    if loads >= MAX_NAME_LOADS then break end
    loads = loads + 1
    ns.Items:Load(itemID, function(id, name)
      if not ns.Items:IsTracked(name) then return end
      local known = ns.Items:GetID(name)
      if not known then
        ns.Items:Learn(name, id, "ah")
        known = id
      end
      if known == id then
        P:Store(id, list, "full")
        ns:Fire("PRICES_UPDATED")
      end
    end)
  end
end

function AH:ProcessReplicate()
  if replicateTimer then replicateTimer:Cancel(); replicateTimer = nil end
  state = "processing"
  local api = C()
  local total = api.GetNumReplicateItems() or 0
  local tracked = self:TrackedIDs()
  local listings, unknown = {}, {}
  local index = 0

  local function Step()
    if not isOpen then
      state = "idle"
      AH:SetStatus("Auction house closed during the full scan; nothing was saved.")
      return
    end
    local last = math.min(index + BATCH, total) - 1
    for i = index, last do
      local name, _, count, _, _, _, _, _, _, buyout, _, _, _, _, _, _, itemID, hasAll = api.GetReplicateItemInfo(i)
      if itemID and count and count > 0 and buyout and buyout > 0 then
        local unit = buyout / count
        if tracked[itemID] then
          Add(listings, itemID, unit, count)
        elseif name then
          if ns.Items:Offer(name, itemID, "ah") then
            tracked[itemID] = true
            Add(listings, itemID, unit, count)
          end
        elseif not hasAll then
          Add(unknown, itemID, unit, count)
        end
      end
    end
    index = last + 1
    if index < total then
      AH:SetStatus(("Reading auctions %s / %s"):format(U.Commas(index), U.Commas(total)), true)
      ns.After(0, Step, "full scan")
    else
      FinishFullScan(listings, unknown, tracked, total)
    end
  end
  Step()
end

---------------------------------------------------------------------------
-- Targeted searches
---------------------------------------------------------------------------
local SORTS
local function Sorts()
  if not SORTS then
    local order = Enum and Enum.AuctionHouseSortOrder and Enum.AuctionHouseSortOrder.Price or 0
    SORTS = { { sortOrder = order, reverseSort = false } }
  end
  return SORTS
end

-- Queue item IDs for a fresh search (duplicates are ignored).
function AH:QueueSearch(itemIDs)
  local added = 0
  for _, id in ipairs(itemIDs) do
    if id and not queued[id] and not (current and current.itemID == id) then
      queued[id] = true
      queue[#queue + 1] = { itemID = id, tries = 0 }
      added = added + 1
    end
  end
  if added > 0 then self:Pump() end
  return added
end

function AH:ClearQueue()
  wipe(queue); wipe(queued)
  if current and current.timer then current.timer:Cancel() end
  current = nil
  self:SetStatus("Refresh stopped.")
  ns:Fire("AH_QUEUE")
end

function AH:SetPaused(value)
  paused = value and true or false
  if not paused then self:Pump() end
end

local function FinishCurrent(listings, totalQty, failed)
  local c = current
  current = nil
  if not c then return end
  if c.timer then c.timer:Cancel() end
  if not failed then
    ns.Pricing:Store(c.itemID, listings or {}, "search")
    local rec = ns.Pricing:Get(c.itemID)
    if rec and totalQty and totalQty > (rec.total or 0) then rec.total = totalQty end
    ns:Fire("PRICES_UPDATED", c.itemID)
  end
  if #queue == 0 then
    AH:SetStatus(failed and "Refresh finished (some items didn't answer)." or "Refresh finished.")
  end
  ns:Fire("AH_QUEUE")
  ns.After(0, function() AH:Pump() end)
end

local function OnTimeout()
  local c = current
  if not c then return end
  c.tries = c.tries + 1
  current = nil
  if c.tries <= SEARCH_RETRIES and isOpen then
    table.insert(queue, 1, c) -- try again first
    queued[c.itemID] = true
    AH:SetStatus(("No answer for %s, retrying (%d/%d)..."):format(U.ItemName(c.itemID) or c.itemID, c.tries, SEARCH_RETRIES))
  else
    AH:SetStatus(("No answer for %s, skipped."):format(U.ItemName(c.itemID) or c.itemID))
  end
  ns:Fire("AH_QUEUE")
  ns.After(0.5, function() AH:Pump() end)
end

-- Send the next search. In manual mode only a click (fromClick = true) may send.
function AH:Pump(fromClick)
  if current or #queue == 0 or not isOpen or not C() then return end
  if paused and not fromClick then return end
  if manualMode and not fromClick then
    self:SetStatus(("%d items waiting: click Refresh to send the next search."):format(#queue))
    return
  end
  local api = C()
  if api.IsThrottledMessageSystemReady and not api.IsThrottledMessageSystemReady() then
    self:SetStatus("Auction house is busy, waiting...")
    return -- AUCTION_HOUSE_THROTTLED_SYSTEM_READY calls Pump again
  end
  local wait = MIN_INTERVAL - (GetTime() - lastSend)
  if wait > 0 and not fromClick then
    ns.After(wait, function() AH:Pump() end)
    return
  end
  current = table.remove(queue, 1)
  queued[current.itemID] = nil
  current.key = api.MakeItemKey(current.itemID)
  current.listings = {}
  lastSend = GetTime()
  self:SetStatus(("Searching %s (%d left)..."):format(U.ItemName(current.itemID) or current.itemID, #queue), true)
  api.SendSearchQuery(current.key, Sorts(), true)
  current.timer = ns.NewTimer(SEARCH_TIMEOUT, OnTimeout)
end

local function ReadCommodity(itemID)
  local api = C()
  local listings = {}
  for i = 1, api.GetNumCommoditySearchResults(itemID) or 0 do
    local r = api.GetCommoditySearchResultInfo(itemID, i)
    if r and r.unitPrice and r.quantity and r.quantity > 0 then
      listings[#listings + 1] = { unit = r.unitPrice, qty = r.quantity }
    end
  end
  local total = api.GetCommoditySearchResultsQuantity and api.GetCommoditySearchResultsQuantity(itemID)
  return listings, total
end

local function ReadItem(itemKey)
  local api = C()
  local listings = {}
  for i = 1, api.GetNumItemSearchResults(itemKey) or 0 do
    local r = api.GetItemSearchResultInfo(itemKey, i)
    if r and r.buyoutAmount and r.buyoutAmount > 0 then
      local qty = (r.quantity and r.quantity > 0) and r.quantity or 1
      listings[#listings + 1] = { unit = r.buyoutAmount / qty, qty = qty }
    end
  end
  return listings
end

ns:On("COMMODITY_SEARCH_RESULTS_UPDATED", function(_, itemID)
  if not current or current.itemID ~= itemID then return end
  local listings, total = ReadCommodity(itemID)
  local api = C()
  if api.HasFullCommoditySearchResults and not api.HasFullCommoditySearchResults(itemID) and #listings == 0 then
    return -- wait for the rest (timeout covers a stall)
  end
  FinishCurrent(listings, total)
end)

ns:On("ITEM_SEARCH_RESULTS_UPDATED", function(_, itemKey)
  if not current or not itemKey or itemKey.itemID ~= current.itemID then return end
  local api = C()
  local listings = ReadItem(itemKey)
  if api.HasFullItemSearchResults and not api.HasFullItemSearchResults(itemKey) and #listings == 0 then
    return
  end
  FinishCurrent(listings)
end)

ns:On("AUCTION_HOUSE_THROTTLED_SYSTEM_READY", function() AH:Pump() end)

ns:On("AUCTION_HOUSE_THROTTLED_MESSAGE_DROPPED", function()
  if current then
    if current.timer then current.timer:Cancel() end
    OnTimeout()
  end
end)

-- If the client blocks automated searches, fall back to one search per click.
ns:On("ADDON_ACTION_BLOCKED", function(_, addonName, func)
  if addonName == ADDON and type(func) == "string" and func:find("SendSearchQuery", 1, true) then
    manualMode = true
    if current then
      queue[#queue + 1] = { itemID = current.itemID, tries = current.tries }
      queued[current.itemID] = true
      if current.timer then current.timer:Cancel() end
      current = nil
    end
    AH:SetStatus("This client needs a click per search: press Refresh to send each one.")
    ns:Fire("AH_QUEUE")
  end
end)

ns:On("REPLICATE_ITEM_LIST_UPDATE", function()
  if state == "replicating" then AH:ProcessReplicate() end
end)

ns:On("AUCTION_HOUSE_SHOW", function()
  isOpen = true
  ns:Fire("AH_OPENED")
end)

ns:AddDiagnostic("auction house", function()
  ns:Log("I", ("AH: open=%s state=%s manualMode=%s paused=%s queued=%d | house %s: %d prices, last full scan %s"):format(
    tostring(isOpen), state, tostring(manualMode), tostring(paused), AH:QueueLength(),
    U.HouseKey(), ns.Pricing:Count(), U.Ago(ns.Pricing:LastFullScan())))
end)

ns:On("AUCTION_HOUSE_CLOSED", function()
  isOpen = false
  if current and current.timer then current.timer:Cancel() end
  current = nil
  wipe(queue); wipe(queued)
  if state == "replicating" then state = "idle" end
  ns:Fire("AH_CLOSED")
end)
