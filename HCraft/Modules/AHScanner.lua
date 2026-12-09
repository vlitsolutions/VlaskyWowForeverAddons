-- Auction house scanning (modern C_AuctionHouse, which Forever uses).
--
-- Full scan: C_AuctionHouse.ReplicateItems() reads every auction once; Blizzard allows it once
-- every 15 minutes for the whole account, and ignores other calls without a word. Many Forever
-- AH addons spend that scan as soon as the AH opens, so HCraft reads every auction list the
-- client receives, whoever asked for it, and searches the rows on screen if none comes. We keep
-- only the items this addon cares about.
-- Refresh: C_AuctionHouse.SendSearchQuery() per item (max 100 queries/minute) for up-to-date
-- listings before you buy. Queries go out one at a time, respect the throttle, time out and
-- retry, and stop when the auction house closes. Gear with random suffixes ("of the Bear") has
-- one AH entry per suffix, so it's found with a name search (SendBrowseQuery, as Blizzard's
-- search box does), then the cheapest suffix's listings are read.
--
-- Prices are a snapshot: listings can sell or change at any time, so every price shows when it
-- was read. Buying happens only on a click in the buy dialog (see the end of this file).
local ADDON, ns = ...
local L = ns.L
local U = ns.U

local AH = {}
ns.AH = AH

local FULL_SCAN_COOLDOWN = 15 * 60
local REPLICATE_WAIT = 30     -- seconds to wait for the auction list before searching the rows on screen
local RETRY_GAP = 120         -- after a request that got no answer, ask again no sooner than this
local REUSE_GAP = 120         -- an auction list that arrives this soon after we read one is the same one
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
local replicateSeenAt         -- when the client last received the whole auction list (anyone's full scan)
local requestedAt             -- when this session last asked Blizzard for one
local explained = false       -- the chat line about Blizzard's limit: once a session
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

-- Seconds until HCraft asks Blizzard for another full scan: 15 minutes after the last auction list
-- it read, and RETRY_GAP after a request that got no answer (the limit went to another addon or
-- character and frees up at a time we can't see, so asking more often only means more waiting).
function AH:FullScanCooldown()
  local now, wait = U.Now(), 0
  local last = ns.Pricing:LastFullScan()
  if last then wait = FULL_SCAN_COOLDOWN - (now - last) end
  if requestedAt then wait = math.max(wait, RETRY_GAP - (now - requestedAt)) end
  return math.max(0, wait)
end

-- An auction list HCraft hasn't read is loaded, less than 15 minutes old: one that came while the AH
-- was closed, say. One loaded before a /reload has an unknown age and may be one we read already, so
-- it doesn't count.
local function UnreadList()
  if not replicateSeenAt or U.Now() - replicateSeenAt > FULL_SCAN_COOLDOWN then return false end
  local api = C()
  if not (api and api.GetNumReplicateItems) or (api.GetNumReplicateItems() or 0) <= 0 then return false end
  local last = ns.Pricing:LastFullScan()
  return not last or replicateSeenAt - last > REUSE_GAP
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
  if ns.RecipeInfo then ns.RecipeInfo:AddTrackedIDs(set) end
  return set
end

---------------------------------------------------------------------------
-- Full scan
---------------------------------------------------------------------------
local function Add(map, itemID, unit, qty, buyout)
  local list = map[itemID]
  if not list then list = {}; map[itemID] = list end
  list[#list + 1] = { unit = unit, qty = qty, buyout = buyout }
end

-- No auction list came after we asked: the account's one full scan per 15 minutes went to another
-- addon or character, or the answer is slow. Say why and let the tabs search the rows on screen. A
-- list that turns up later is still read (REPLICATE_ITEM_LIST_UPDATE below).
local function ReplicateTimedOut()
  replicateTimer = nil
  if state ~= "replicating" then return end
  state = "idle"
  ns:Log("W", ("full scan: no auction list after %d s (Blizzard's 15-minute limit, used by another addon or character?)"):format(REPLICATE_WAIT))
  AH:SetStatus(L["No full scan from Blizzard yet (one per 15 minutes per account): searching the rows on screen meanwhile."])
  if not explained then -- the status line says it in short after that
    explained = true
    ns:Print(L["Blizzard hasn't sent the auction list for the full scan yet. It allows one full scan every 15 minutes for your whole account, and another addon or character may have used it. HCraft searches the rows on screen meanwhile and reads the next full scan that arrives, whichever addon asked for it."])
  end
  ns:Fire("AH_FULL_SCAN_FAILED")
end

function AH:StartFullScan()
  if not isOpen or not C() then return false, L["Open the auction house first."] end
  if state ~= "idle" then return false, L["A full scan is already running."] end
  local wait = self:FullScanCooldown()
  if wait > 0 then
    return false, (L["Blizzard allows one full scan every 15 minutes: next in %s."]):format(U.Duration(wait))
  end
  if UnreadList() then -- one we haven't read is here already: read it, no need to ask
    ns:Log("AH", "full scan: reading the auction list loaded " .. U.Ago(replicateSeenAt))
    self:ProcessReplicate()
    return true
  end
  state = "replicating"
  requestedAt = U.Now()
  self:SetStatus(L["Full scan requested, waiting for the auction house..."])
  C().ReplicateItems()
  if replicateTimer then replicateTimer:Cancel() end
  replicateTimer = ns.NewTimer(REPLICATE_WAIT, ReplicateTimedOut, "full scan wait")
  return true
end

-- Prices are as old as the list: a search made since it came is newer and stays.
local function StoreFull(itemID, list, listTime)
  local cur = ns.Pricing:Get(itemID)
  if cur and cur.t and cur.t > listTime then return end
  ns.Pricing:Store(itemID, list, "full", listTime)
end

local function FinishFullScan(listings, unknown, tracked, total, listTime)
  local stored, listed = 0, 0
  for itemID in pairs(tracked) do
    StoreFull(itemID, listings[itemID] or {}, listTime) -- not in the scan = none listed
    stored = stored + 1
    if listings[itemID] then listed = listed + 1 end
  end
  ns.db.lastFullScan[U.HouseKey()] = math.max(listTime or 0, ns.db.lastFullScan[U.HouseKey()] or 0)
  state = "idle"
  AH:SetStatus((L["Full scan done: %d tracked items priced."]):format(stored))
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
        StoreFull(id, list, listTime)
        ns:Fire("PRICES_UPDATED")
      end
    end)
  end
end

function AH:ProcessReplicate()
  if replicateTimer then replicateTimer:Cancel(); replicateTimer = nil end
  state = "processing"
  local listTime = replicateSeenAt or U.Now() -- prices are as old as the list
  local api = C()
  local total = api.GetNumReplicateItems() or 0
  local tracked = self:TrackedIDs()
  local listings, unknown = {}, {}
  local index = 0
  local suffixSeen = {}

  local function Step()
    if not isOpen then
      state = "idle"
      AH:SetStatus(L["Auction house closed during the full scan; nothing was saved."])
      return
    end
    local last = math.min(index + BATCH, total) - 1
    for i = index, last do
      local name, _, count, _, _, _, _, _, _, buyout, _, _, _, _, _, _, itemID, hasAll = api.GetReplicateItemInfo(i)
      if itemID and count and count > 0 and buyout and buyout > 0 then
        local unit = buyout / count
        if tracked[itemID] then
          Add(listings, itemID, unit, count, buyout)
          if name and not suffixSeen[itemID] and name:find(" of ", 1, true) then
            suffixSeen[itemID] = true
            local base = U.ItemName(itemID)
            if base and name ~= base and name:sub(1, #base + 4) == base .. " of " then AH:MarkSuffix(itemID, name) end
          end
        elseif name then
          if ns.Items:Offer(name, itemID, "ah") then
            tracked[itemID] = true
            Add(listings, itemID, unit, count, buyout)
          end
        elseif not hasAll then
          Add(unknown, itemID, unit, count, buyout)
        end
      end
    end
    index = last + 1
    if index < total then
      AH:SetStatus((L["Reading auctions %s / %s"]):format(U.Commas(index), U.Commas(total)), true)
      ns.After(0, Step, "full scan")
    else
      FinishFullScan(listings, unknown, tracked, total, listTime)
    end
  end
  Step()
end

---------------------------------------------------------------------------
-- Targeted searches
---------------------------------------------------------------------------
-- The same sorts Blizzard's Buy tab uses: price, then name.
local SORTS
local function Sorts()
  if not SORTS then
    local E = Enum and Enum.AuctionHouseSortOrder
    SORTS = { { sortOrder = E and E.Price or 0, reverseSort = false }, { sortOrder = E and E.Name or 1, reverseSort = false } }
  end
  return SORTS
end

-- From the latest search of each item: commodity or not, and its listings by auction ID.
local isCommodity, auctions = {}, {}
function AH:IsCommodity(itemID) return isCommodity[itemID] end
function AH:GetAuctions(itemID) return auctions[itemID] end

-- Random-suffix gear (Data/Items.lua, or seen with a suffix in game): searched by name.
function AH:IsSuffixItem(itemID)
  return itemID ~= nil and ((ns.Data.RandomSuffixItems and ns.Data.RandomSuffixItems[itemID])
    or (ns.db and ns.db.suffixItems[itemID])) and true or false
end
function AH:MarkSuffix(itemID, seenAs)
  if not itemID or not ns.db or ns.db.suffixItems[itemID] then return end
  ns.db.suffixItems[itemID] = true
  ns:Log("AH", ("%s comes with random suffixes (%s): searched by name from now on"):format(U.ItemName(itemID) or itemID, seenAs or "?"))
end

-- Queue item IDs for a fresh search (duplicates are ignored). front = search these first.
function AH:QueueSearch(itemIDs, front)
  local added = 0
  for _, id in ipairs(itemIDs) do
    if id and not (current and current.itemID == id) then
      if queued[id] and front then
        for i, q in ipairs(queue) do
          if q.itemID == id then table.remove(queue, i) break end
        end
        queued[id] = nil
      end
      if not queued[id] then
        queued[id] = true
        local entry = { itemID = id, tries = 0 }
        if front then table.insert(queue, 1 + added, entry) else queue[#queue + 1] = entry end
        added = added + 1
      end
    end
  end
  if added > 0 then self:Pump() end
  return added
end

function AH:ClearQueue()
  wipe(queue); wipe(queued)
  if current and current.timer then current.timer:Cancel() end
  current = nil
  self:SetStatus(L["Refresh stopped."])
  ns:Fire("AH_QUEUE")
end

function AH:SetPaused(value)
  paused = value and true or false
  if not paused then self:Pump() end
end

-- One refresh run's counts, for the line written when it finishes.
local run = { searches = 0, waits = 0, retries = 0, skipped = 0 }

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
    local extra = {}
    if run.waits > 0 then extra[#extra + 1] = (L["waited for the AH %d times"]):format(run.waits) end
    if run.retries > 0 then extra[#extra + 1] = (L["%d retried"]):format(run.retries) end
    if run.skipped > 0 then extra[#extra + 1] = (L["%d didn't answer"]):format(run.skipped) end
    AH:SetStatus((L["Refresh finished: %d searches%s."]):format(run.searches, #extra > 0 and (", " .. table.concat(extra, ", ")) or ""))
    run.searches, run.waits, run.retries, run.skipped = 0, 0, 0, 0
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
    -- start over (name search again for suffix gear), after the others, so one silent item
    -- can't hold up the rest
    c.step, c.key, c.browse, c.waiting = nil, nil, nil, nil
    queue[#queue + 1] = c
    queued[c.itemID] = true
    run.retries = run.retries + 1
    AH:SetStatus((L["No answer for %s, retrying (%d/%d)..."]):format(U.ItemName(c.itemID) or c.itemID, c.tries, SEARCH_RETRIES))
  else
    run.skipped = run.skipped + 1
    AH:SetStatus((L["No answer for %s, skipped."]):format(U.ItemName(c.itemID) or c.itemID))
  end
  ns:Fire("AH_QUEUE")
  ns.After(0.5, function() AH:Pump() end)
end

local GetInstant = (C_Item and C_Item.GetItemInfoInstant) or GetItemInfoInstant
local function IsGear(itemID)
  if not GetInstant then return false end
  local ok, _, _, _, _, _, classID = pcall(GetInstant, itemID)
  return ok and (classID == 2 or classID == 4)
end

local pollQueued = false

-- Send the next query: a new item from the queue, or the next step for the current one (suffix
-- gear: the name search, then the cheapest suffix's listings). In manual mode only a click
-- (fromClick = true) may send.
function AH:Pump(fromClick)
  if not isOpen or not C() then return end
  if current and not current.waiting then return end -- an answer is pending
  if not current and #queue == 0 then return end
  if paused and not fromClick then return end
  if manualMode and not fromClick then
    self:SetStatus((L["%d items waiting: click Refresh to send the next search."]):format(#queue + (current and 1 or 0)))
    return
  end
  local api = C()
  if api.IsThrottledMessageSystemReady and not api.IsThrottledMessageSystemReady() then
    -- AUCTION_HOUSE_THROTTLED_SYSTEM_READY calls Pump again; look again in a second too, so a
    -- missed event (or another addon sending first) can't stall the queue
    if not pollQueued then
      pollQueued = true
      run.waits = run.waits + 1
      ns.After(1, function() pollQueued = false; AH:Pump() end, "AH throttle poll")
    end
    self:SetStatus(L["Auction house is busy, waiting..."], true)
    return
  end
  local wait = MIN_INTERVAL - (GetTime() - lastSend)
  if wait > 0 and not fromClick then
    ns.After(wait, function() AH:Pump() end)
    return
  end
  if not current then
    current = table.remove(queue, 1)
    queued[current.itemID] = nil
    if self:IsSuffixItem(current.itemID) and api.SendBrowseQuery then
      local name = U.ItemName(current.itemID)
      if name then current.step, current.searchName = "browse", name end
    end
    current.step = current.step or "item"
  end
  current.waiting = nil
  lastSend = GetTime()
  run.searches = run.searches + 1
  local label = U.ItemName(current.itemID) or current.itemID
  if current.step == "browse" then
    self:SetStatus((L["Searching %s, every suffix (%d left)..."]):format(label, #queue), true)
    api.SendBrowseQuery({ searchString = current.searchName, sorts = Sorts(), filters = {}, itemClassFilters = {} })
  else
    current.key = current.key or api.MakeItemKey(current.itemID)
    self:SetStatus((L["Searching %s (%d left)..."]):format(label, #queue), true)
    api.SendSearchQuery(current.key, Sorts(), false) -- as Blizzard's Buy tab: own auctions not split out
  end
  if current.timer then current.timer:Cancel() end
  current.timer = ns.NewTimer(SEARCH_TIMEOUT, OnTimeout)
end

local function ReadCommodity(itemID)
  local api = C()
  isCommodity[itemID] = true
  local listings = {}
  for i = 1, api.GetNumCommoditySearchResults(itemID) or 0 do
    local r = api.GetCommoditySearchResultInfo(itemID, i)
    if r and r.unitPrice and r.quantity and r.quantity > 0 then
      listings[#listings + 1] = { unit = r.unitPrice, qty = r.quantity, buyout = r.unitPrice * r.quantity }
    end
  end
  local total = api.GetCommoditySearchResultsQuantity and api.GetCommoditySearchResultsQuantity(itemID)
  ns.Pricing:SetKind(itemID, "commodity")
  return listings, total
end

-- Items (writs, gear, crates): every auction holds one item, and the item search shows identical
-- ones as one row, `quantity` auctions at `buyoutAmount` EACH (the full scan lists each of them as
-- its own auction of 1). PlaceBid on the row's auctionID buys one of them, at that price.
local function ReadItem(itemKey)
  local api = C()
  local listings, list, total = {}, {}, 0
  for i = 1, api.GetNumItemSearchResults(itemKey) or 0 do
    local r = api.GetItemSearchResultInfo(itemKey, i)
    local price = r and r.buyoutAmount
    if price and price > 0 then
      local qty = (r.quantity and r.quantity > 0) and r.quantity or 1
      total = total + qty
      listings[#listings + 1] = { unit = price, qty = qty, single = true }
      if r.auctionID and not r.containsOwnerItem then
        list[#list + 1] = { auctionID = r.auctionID, price = price, qty = qty, itemKey = itemKey }
      end
    end
  end
  table.sort(list, function(a, b) return a.price < b.price end)
  isCommodity[itemKey.itemID] = false
  auctions[itemKey.itemID] = list
  ns.Pricing:SetKind(itemKey.itemID, "item")
  return listings, total
end

ns:On("COMMODITY_SEARCH_RESULTS_UPDATED", function(_, itemID)
  if not current or current.waiting or current.itemID ~= itemID then return end
  local listings, total = ReadCommodity(itemID)
  local api = C()
  if api.HasFullCommoditySearchResults and not api.HasFullCommoditySearchResults(itemID) and #listings == 0 then
    return -- wait for the rest (timeout covers a stall)
  end
  FinishCurrent(listings, total)
end)

-- Go on with the current item's next query (sent by Pump, which respects the throttle).
local function NextStep(c, step, key)
  if c.timer then c.timer:Cancel(); c.timer = nil end
  c.step, c.key, c.waiting = step, key, true
  AH:Pump()
end

ns:On("ITEM_SEARCH_RESULTS_UPDATED", function(_, itemKey)
  local c = current
  if not c or c.waiting or c.step ~= "item" or not itemKey or itemKey.itemID ~= c.itemID then return end
  if c.key and (itemKey.itemSuffix or 0) ~= (c.key.itemSuffix or 0) then return end -- another suffix
  local api = C()
  local listings, total = ReadItem(itemKey)
  if api.HasFullItemSearchResults and not api.HasFullItemSearchResults(itemKey) and #listings == 0 then
    return
  end
  if c.browse then
    -- the other suffixes at their cheapest price, one listing each
    for i = 2, #c.browse do
      local r = c.browse[i]
      listings[#listings + 1] = { unit = r.minPrice, qty = 1, buyout = r.minPrice }
    end
    FinishCurrent(listings, c.browseTotal)
    return
  end
  if #listings == 0 and not c.probed and api.SendBrowseQuery and IsGear(c.itemID) then
    -- nothing under the plain item: gear may only exist with suffixes ("of the Bear")
    local name = U.ItemName(c.itemID)
    if name then
      c.probed, c.searchName = true, name
      NextStep(c, "browse", nil)
      return
    end
  end
  FinishCurrent(listings, total)
end)

local function OnBrowseResults()
  local c = current
  if not c or c.waiting or c.step ~= "browse" then return end
  local api = C()
  local rows, total, suffixed = {}, 0, false
  for _, r in ipairs(api.GetBrowseResults() or {}) do
    local key = r.itemKey
    if key and key.itemID == c.itemID and r.minPrice and not U.IsSecret(r.minPrice) and r.minPrice > 0 then
      rows[#rows + 1] = r
      total = total + (r.totalQuantity or 0)
      if (key.itemSuffix or 0) ~= 0 then suffixed = true end
    end
  end
  if #rows == 0 and api.HasFullBrowseResults and not api.HasFullBrowseResults() then
    if not c.askedMore and api.RequestMoreBrowseResults then
      c.askedMore = true
      api.RequestMoreBrowseResults()
    end
    return -- more results are coming (AUCTION_HOUSE_BROWSE_RESULTS_ADDED); the timeout covers a stall
  end
  if suffixed then AH:MarkSuffix(c.itemID, "AH search") end
  if #rows == 0 then
    FinishCurrent({}, 0) -- none listed, under any suffix
    return
  end
  table.sort(rows, function(a, b) return a.minPrice < b.minPrice end)
  c.browse, c.browseTotal = rows, total
  NextStep(c, "item", rows[1].itemKey) -- the cheapest suffix's listings, so it can be bought
end
ns:On("AUCTION_HOUSE_BROWSE_RESULTS_UPDATED", OnBrowseResults)
ns:On("AUCTION_HOUSE_BROWSE_RESULTS_ADDED", OnBrowseResults)
ns:On("AUCTION_HOUSE_BROWSE_FAILURE", function()
  if current and current.step == "browse" and not current.waiting then
    if current.timer then current.timer:Cancel() end
    OnTimeout()
  end
end)

ns:On("AUCTION_HOUSE_THROTTLED_SYSTEM_READY", function() AH:Pump() end)

ns:On("AUCTION_HOUSE_THROTTLED_MESSAGE_DROPPED", function()
  if current and not current.waiting then
    if current.timer then current.timer:Cancel() end
    OnTimeout()
  end
end)

-- If the client blocks automated searches, fall back to one search per click.
ns:On("ADDON_ACTION_BLOCKED", function(_, addonName, func)
  if addonName == ADDON and type(func) == "string" and (func:find("SendSearchQuery", 1, true) or func:find("SendBrowseQuery", 1, true)) then
    manualMode = true
    if current then
      queue[#queue + 1] = { itemID = current.itemID, tries = current.tries }
      queued[current.itemID] = true
      if current.timer then current.timer:Cancel() end
      current = nil
    end
    AH:SetStatus(L["This client needs a click per search: press Refresh to send each one."])
    ns:Fire("AH_QUEUE")
  end
end)

-- The client received the whole auction list: our answer, a late one, or another addon's full scan.
ns:On("REPLICATE_ITEM_LIST_UPDATE", function()
  local api = C()
  if not (api and api.GetNumReplicateItems) or (api.GetNumReplicateItems() or 0) <= 0 then
    ns:Log("AH", "full scan: an empty auction list arrived; prices kept")
    return
  end
  replicateSeenAt = U.Now()
  if state == "replicating" then
    AH:ProcessReplicate()
  elseif state == "idle" and isOpen then
    local last = ns.Pricing:LastFullScan()
    if not last or replicateSeenAt - last > REUSE_GAP then
      ns:Log("AH", "full scan: an auction list arrived that HCraft didn't ask for (another addon's full scan, or a late answer): reading it")
      AH:ProcessReplicate()
    end
  end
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
  if replicateTimer then replicateTimer:Cancel(); replicateTimer = nil end
  ns:Fire("AH_CLOSED")
end)

---------------------------------------------------------------------------
-- Buying, only from a click on one of the buy dialog's buttons. WoW needs a click (a hardware
-- event) for PlaceBid and StartCommoditiesPurchase, so Send makes that call first, straight from
-- the click, before anything else runs; otherwise WoW blocks it ("Interface action failed because
-- of an AddOn").
--   item (writs, gear, crates): PlaceBid(auctionID, price) buys one auction, so one item, at the
--     price on the button -> AUCTION_HOUSE_PURCHASE_COMPLETED / AUCTION_HOUSE_SHOW_ERROR
--   commodity: StartCommoditiesPurchase -> COMMODITY_PRICE_UPDATED, the AH's price. If it isn't
--     above the price on the button, ConfirmCommoditiesPurchase follows at once (it needs no
--     click); if it is, the purchase is cancelled and the button shows the new price.
-- After each purchase the item is searched again, so the next price is current.
---------------------------------------------------------------------------
local Buy = { state = "idle", requote = {} } -- idle | quoting | buying | done | failed | repriced | unknown
ns.Buy = Buy
local BUY_TIMEOUT = 12
local REQUOTE_FOR = 120 -- seconds a higher price from the AH stays on the button

local function SetBuy(state, message)
  Buy.state, Buy.message = state, message
  if message then ns:Log("AH", "buy: " .. message) end
  ns:Fire("BUY_UPDATE", Buy)
end

function Buy:IsBusy() return self.state == "quoting" or self.state == "buying" end

local function OfferName(o) return U.LocalItemName(o.itemID, o.name) or tostring(o.itemID) end

local function SearchAgain(itemID)
  if itemID and isOpen then AH:QueueSearch({ itemID }, true) end
end

-- What one click buys now, from the latest search: { itemID, qty, price = total copper,
-- each = copper per item, auctionID (items), left = items still wanted }, or nil and why:
-- "searching" (no search yet), "none" (none listed), "short" (fewer listed than wanted).
-- Items are bought one auction (one item) per click; commodities all at once.
function Buy:Offer(itemID, qty)
  local kind = isCommodity[itemID]
  if kind == nil then return nil, "searching" end
  if kind == false then
    local a = auctions[itemID] and auctions[itemID][1]
    if not a then return nil, "none" end
    return { itemID = itemID, qty = 1, price = a.price, each = a.price, auctionID = a.auctionID, left = qty }
  end
  local cost, enough = ns.Pricing:Cost(itemID, qty)
  if not cost then return nil, "none" end
  if enough == false then return nil, "short" end
  local rq = self.requote[itemID]
  if rq and rq.qty == qty and GetTime() - rq.t < REQUOTE_FOR and rq.total > cost then cost = rq.total end
  return { itemID = itemID, qty = qty, price = cost, each = math.ceil(cost / qty), left = qty }
end

-- The click's purchase. Nothing may come before the AH call: no logging, no UI change.
function Buy:Send(offer)
  self.sending, self.blocked = offer, nil
  if offer.auctionID then
    C_AuctionHouse.PlaceBid(offer.auctionID, offer.price)
  else
    C_AuctionHouse.StartCommoditiesPurchase(offer.itemID, offer.qty, offer.each)
  end
  self.sending = nil
  ns.Call("buy", self.Sent, self, offer)
end

function Buy:Sent(offer)
  self.offer, self.price = offer, offer.price
  if self.timer then self.timer:Cancel() end
  if self.blocked then self:Blocked(self.blocked) return end
  if offer.auctionID then
    SetBuy("buying", (L["buying %s for %s"]):format(OfferName(offer), U.Money(offer.price)))
  else
    SetBuy("quoting", (L["asking the AH for %d x %s"]):format(offer.qty, OfferName(offer)))
  end
  self.timer = ns.NewTimer(BUY_TIMEOUT, function()
    if Buy.state == "quoting" then
      SetBuy("failed", L["the AH didn't answer with a price; try again"])
    elseif Buy.state == "buying" then
      SetBuy("unknown", L["no answer from the AH: check your mailbox before buying again"])
    end
  end, "buy timeout")
end

-- WoW refused the call. Log whether the AH function is still Blizzard's own (another addon may
-- have replaced it), and point to Blizzard's Buy tab, which always works.
function Buy:Blocked(func)
  self.blocked = nil
  if self.timer then self.timer:Cancel() end
  local fn = tostring(func):match("([%a_]+)%(") or tostring(func)
  local secure, by = true, nil
  if issecurevariable and C_AuctionHouse[fn] then secure, by = issecurevariable(C_AuctionHouse, fn) end
  ns:Log("W", ("purchase blocked: %s; C_AuctionHouse.%s is %s"):format(tostring(func), fn,
    secure and "Blizzard's own" or ("replaced by " .. tostring(by))))
  SetBuy("failed", L["WoW blocked the purchase (%s). Shift-click the item above to buy it in Blizzard's Buy tab."]:format(tostring(func)))
end

function Buy:Cancel()
  if self.state == "quoting" then
    local api = C()
    if api and api.CancelCommoditiesPurchase then api.CancelCommoditiesPurchase() end
  end
  if self.timer then self.timer:Cancel() end
  self.offer = nil
  if self.state ~= "idle" then SetBuy("idle") end
end

local function Bought()
  local o = Buy.offer
  if Buy.timer then Buy.timer:Cancel() end
  Buy.requote[o.itemID] = nil
  if o.auctionID then -- that auction is gone; the next click takes the next-cheapest one
    local list = auctions[o.itemID]
    for i, a in ipairs(list or {}) do
      if a.auctionID == o.auctionID then table.remove(list, i) break end
    end
  end
  SetBuy("done", L["bought %s for %s; it arrives in your mailbox"]:format(OfferName(o), U.Money(o.price)))
  ns:Fire("BUY_DONE", o)
  SearchAgain(o.itemID)
end

local function Failed(message)
  local o = Buy.offer
  if Buy.timer then Buy.timer:Cancel() end
  SetBuy("failed", message)
  if o then SearchAgain(o.itemID) end
end

ns:On("COMMODITY_PRICE_UPDATED", function(_, unit, total)
  local o = Buy.offer
  if Buy.state ~= "quoting" or not o or o.auctionID then return end
  if Buy.timer then Buy.timer:Cancel() end
  local api = C()
  if total > o.price then
    -- never more than the button showed: cancel, and let the next click take the new price
    if api.CancelCommoditiesPurchase then api.CancelCommoditiesPurchase() end
    Buy.requote[o.itemID] = { qty = o.qty, total = total, t = GetTime() }
    SetBuy("repriced", (L["the price rose to %s (the button showed %s): click again to buy at the new price"]):format(U.Money(total), U.Money(o.price)))
    return
  end
  o.price, Buy.price = total, total
  SetBuy("buying", (L["buying %d x %s for %s"]):format(o.qty, OfferName(o), U.Money(total)))
  api.ConfirmCommoditiesPurchase(o.itemID, o.qty)
  Buy.timer = ns.NewTimer(BUY_TIMEOUT, function()
    if Buy.state == "buying" then SetBuy("unknown", L["no answer from the AH: check your mailbox before buying again"]) end
  end, "buy timeout")
end)
ns:On("COMMODITY_PRICE_UNAVAILABLE", function()
  if Buy.state == "quoting" then Failed(L["not enough listed any more: searching again"]) end
end)
ns:On("COMMODITY_PURCHASE_SUCCEEDED", function()
  if Buy.state == "buying" and Buy.offer and not Buy.offer.auctionID then Bought() end
end)
ns:On("COMMODITY_PURCHASE_FAILED", function()
  if Buy.state == "buying" then Failed(L["the purchase failed (prices changed?): searching again"]) end
end)
ns:On("AUCTION_HOUSE_PURCHASE_COMPLETED", function(_, auctionID)
  if Buy.state == "buying" and Buy.offer and Buy.offer.auctionID == auctionID then Bought() end
end)
ns:On("AUCTION_HOUSE_SHOW_ERROR", function()
  if Buy:IsBusy() then Failed(L["the auction house refused it (sold already?): searching again"]) end
end)
ns:On("ADDON_ACTION_BLOCKED", function(_, addonName, func)
  if addonName ~= ADDON or type(func) ~= "string" then return end
  if not (func:find("Commodit", 1, true) or func:find("PlaceBid", 1, true)) then return end
  if Buy.sending then
    Buy.blocked = func -- during the call itself: Sent reports it
  elseif Buy:IsBusy() then
    Buy:Blocked(func)
  end
end)
ns:On("AUCTION_HOUSE_CLOSED", function() Buy:Cancel() end)
