-- Two extra auction house tabs, "Craftsman" and "Waylaid", in a column on the AH window's right
-- side, so they can't collide with Blizzard's or other addons' tabs along the bottom (Auctionator
-- adds several). Our tabs and panels are our own frames: we never write to Blizzard's AH frames,
-- we only hook the bottom tabs' clicks to hide our panel again.
-- Without the modern AuctionHouseFrame the panels dock beside the AH window instead.
local _, ns = ...
local L = ns.L
local U, W = ns.U, ns.UI.W

local AT = {}
ns.UI.AuctionTabs = AT

local host, integrated, container
local defs, tabs, panels = {}, {}, {}
local activeID
AT.tabs, AT.panels = tabs, panels -- read by /hcraft diag and the tests

---------------------------------------------------------------------------
-- Shared top bar: Full scan / Refresh shown / Stop + status
---------------------------------------------------------------------------
local function TopBar(parent, getRefreshIDs)
  local bar = CreateFrame("Frame", nil, parent)
  bar:SetHeight(24)
  local full = W.Button(bar, L["Full scan"], 110, 22, function()
    local ok, why = ns.AH:StartFullScan()
    if not ok and why then ns.AH:SetStatus(why) end
  end)
  full:SetPoint("LEFT", 0, 0)
  full:SetScript("OnEnter", function(self)
    GameTooltip:SetOwner(self, "ANCHOR_TOP")
    GameTooltip:SetText(L["Full scan"], 1, 0.82, 0)
    GameTooltip:AddLine(L["Reads every auction once and keeps prices for all writ items, recipes, crates and bundle materials. It also finds item IDs for things the addon hasn't seen yet. Blizzard allows one full scan every 15 minutes."], 1, 1, 1, true)
    GameTooltip:Show()
  end)
  full:SetScript("OnLeave", function() GameTooltip:Hide() end)
  local refresh = W.Button(bar, L["Refresh shown"], 120, 22, function()
    local ids = getRefreshIDs()
    if ns.AH:IsManualMode() then
      ns.AH:QueueSearch(ids)
      ns.AH:Pump(true) -- one search per click
    else
      local added = ns.AH:QueueSearch(ids)
      if added == 0 then ns.AH:SetStatus(L["Nothing to refresh: run a full scan first so item IDs are known."]) end
    end
  end)
  refresh:SetPoint("LEFT", full, "RIGHT", 4, 0)
  refresh:SetScript("OnEnter", function(self)
    GameTooltip:SetOwner(self, "ANCHOR_TOP")
    GameTooltip:SetText(L["Refresh shown"], 1, 0.82, 0)
    GameTooltip:AddLine(L["Searches the rows you can see one item at a time for current listings (well under Blizzard's 100 searches a minute). Use it right before buying: listings sell and prices change."], 1, 1, 1, true)
    GameTooltip:Show()
  end)
  refresh:SetScript("OnLeave", function() GameTooltip:Hide() end)
  local stop = W.Button(bar, L["Stop"], 60, 22, function() ns.AH:ClearQueue() end)
  stop:SetPoint("LEFT", refresh, "RIGHT", 4, 0)
  local status = W.Text(bar, "GameFontHighlightSmall")
  status:SetPoint("LEFT", stop, "RIGHT", 10, 0)
  status:SetPoint("RIGHT", bar, "RIGHT", 0, 0)
  status:SetWordWrap(false)
  bar.full, bar.status = full, status

  function bar:Update()
    local wait = ns.AH:FullScanCooldown()
    if wait > 0 then
      full:SetText(L["Full scan %s"]:format(U.Duration(wait)))
      full:SetEnabled(false)
    else
      full:SetText(L["Full scan"])
      full:SetEnabled(ns.AH:IsOpen())
    end
    W.FitButton(full)
    local text = ns.AH:GetStatus()
    if text == "" then
      text = L["Last full scan: %s"]:format(U.Ago(ns.Pricing:LastFullScan()))
    end
    local q = ns.AH:QueueLength()
    if q > 0 then text = text .. U.Color(U.COLOR.gray, (L["   (%d queued)"]):format(q)) end
    status:SetText(text)
  end
  bar.elapsed = 0
  bar:SetScript("OnUpdate", function(self, elapsed)
    self.elapsed = self.elapsed + elapsed
    if self.elapsed > 1 then self.elapsed = 0; ns.Call("AH status bar", self.Update, self) end
  end)
  return bar
end

local function AgeText(t)
  if not t then return U.Color(U.COLOR.dim, L["not scanned"]) end
  local fresh = ns.Pricing:Freshness(t)
  local color = fresh == "old" and U.COLOR.red or (fresh == "stale" and U.COLOR.gray or U.COLOR.white)
  return U.Color(color, U.Ago(t))
end

local NOTE = L["Click a row to buy what it needs (prices are searched again first). Shift-click an item to search it in Blizzard's Buy tab. Red = prices older than a day, * = fewer listed than you need."]

---------------------------------------------------------------------------
-- Craftsman panel
---------------------------------------------------------------------------
local Craftsman = { id = "craftsman", title = L["Craftsman"] }

local CRAFTSMAN_COLUMNS = {
  { key = "status", title = "", width = 24, align = "CENTER" },
  { key = "name", title = L["Order"], width = 160 },
  { key = "zone", title = L["Turn-in zone"], width = 100 },
  { key = "rep", title = L["Rep"], width = 38, align = "RIGHT", number = true },
  { key = "writ", title = L["Writ"], width = 106, align = "RIGHT", money = true, tooltip = L["Cheapest single listing of the writ (blank if you carry one)."] },
  { key = "item", title = L["Item"], width = 112, align = "RIGHT", money = true, tooltip = L["Cheapest way to buy the crafted item(s) you're missing. Gear with random suffixes (of the Bear...) counts the cheapest suffix."] },
  { key = "total", title = L["You pay"], width = 96, align = "RIGHT", money = true, tooltip = L["Writ (if not carried) + missing items."] },
  { key = "rpg", title = L["Rep/g"], width = 42, align = "RIGHT", number = true, tooltip = L["Reputation per gold spent."] },
  { key = "age", title = L["Prices"], width = 0, align = "RIGHT" },
}

function Craftsman:Create(parent)
  self.state = ns.db.window.ahWritsFilter or { group = "zone" }
  ns.db.window.ahWritsFilter = self.state
  if self.state.hideDone == nil then self.state.hideDone = true end -- done orders can't be handed in again
  local function Changed() self:Refresh() end
  self.top = TopBar(parent, function() return self:RefreshIDs() end)
  self.top:SetPoint("TOPLEFT", 6, -6)
  self.top:SetPoint("TOPRIGHT", -6, -6)
  local filters = ns.UI.WritView.FilterBar(parent, self.state, Changed, true)
  filters:SetPoint("TOPLEFT", self.top, "BOTTOMLEFT", 0, -4)
  filters:SetPoint("TOPRIGHT", self.top, "BOTTOMRIGHT", 0, -4)
  local checks = ns.UI.WritView.FilterChecks(parent, self.state, Changed)
  checks:SetPoint("TOPLEFT", filters, "BOTTOMLEFT", 0, -2)
  checks:SetPoint("TOPRIGHT", filters, "BOTTOMRIGHT", 0, -2)
  self.summary = W.Text(parent, "GameFontHighlightSmall")
  self.summary:SetPoint("TOPRIGHT", checks, "TOPRIGHT", 0, -4)
  self.summary:SetJustifyH("RIGHT")
  self.note = W.Text(parent, "GameFontDisableSmall", NOTE)
  self.note:SetPoint("BOTTOMLEFT", 8, 6)
  self.note:SetPoint("BOTTOMRIGHT", -8, 6)
  self.collapsed = ns.db.window.ahWritsCollapsed or {}
  ns.db.window.ahWritsCollapsed = self.collapsed
  self.table = W.Table(parent, CRAFTSMAN_COLUMNS, { name = "AH craftsman", sortKey = "rpg", sortAsc = false, collapsed = self.collapsed,
    emptyText = L["No writs match these filters."] })
  self.table:SetPoint("TOPLEFT", checks, "BOTTOMLEFT", 0, -4)
  self.table:SetPoint("BOTTOMRIGHT", -6, 22)
end

function Craftsman:Visible()
  local st = self.state
  return ns.Writs:Filter({ rep = st.rep, zone = st.zone, prof = st.prof, inBags = st.inBags, hideDone = st.hideDone, search = st.search })
end

-- The receipt row shows unless a filter narrows the list.
function Craftsman:ShowsReceipt()
  local st = self.state
  return not (st.rep or st.zone or st.prof or st.inBags or (st.search and st.search ~= ""))
end

function Craftsman:RefreshIDs()
  local ids, seen = {}, {}
  local function Add(id) if id and not seen[id] then seen[id] = true; ids[#ids + 1] = id end end
  if self:ShowsReceipt() then -- the three crates that were cheapest last time
    local order = {}
    for _, id in ipairs(ns.Crates:EmptyCrateIDs()) do
      local price = ns.Pricing:Cost(id, 1)
      if price then order[#order + 1] = { id = id, cost = price } end
    end
    table.sort(order, function(a, b) return a.cost < b.cost end)
    for i = 1, math.min(3, #order) do Add(order[i].id) end
  end
  for _, writ in ipairs(self:Visible()) do
    local c = ns.Pricing:WritCost(writ)
    if not c.carried then Add(writ.itemID) end
    if c.missingQty > 0 then Add(c.itemID) end
    if #ids >= 120 then break end
  end
  return ids
end

local function CraftsmanRow(writ)
  local V = ns.UI.WritView
  local P = ns.Pricing
  local c = P:WritCost(writ)
  local status, statusSort = V.Status(writ)
  local rep, repValue = V.Rep(writ)
  local money = {}
  -- each price cell: the item's icon on the left, the money in aligned gold/silver/copper slots
  local writText = U.IconText(writ.itemID, 14)
  if c.carried then
    writText = writText .. " " .. U.Color(U.COLOR.green, L["in bags"])
  elseif c.writPrice then
    money.writ = P:Cell(c.writPrice, c.writAge, c.writEnough)
  else
    writText = writText .. " " .. P:Format(nil, c.writAge)
  end
  local itemText
  if not c.itemID then
    itemText = U.Color(U.COLOR.dim, L["ID not found yet"])
  elseif c.missingQty == 0 then
    itemText = U.IconText(c.itemID, 14) .. " " .. U.Color(U.COLOR.green, L["have it"])
  else
    itemText = U.IconText(c.itemID, 14)
    if c.itemMissing then money.item = P:Cell(c.itemMissing, c.itemAge, c.itemEnough) else itemText = itemText .. " " .. P:Format(nil, c.itemAge) end
  end
  local totalText = ""
  if c.total > 0 then
    money.total = P:Cell(c.total, c.oldest, nil, (not c.complete) and "+" or nil)
  elseif c.complete then
    totalText = U.Color(U.COLOR.green, L["nothing to buy"])
  else
    totalText = U.Color(U.COLOR.dim, "?")
  end
  return {
    icon = U.ItemIcon(writ.itemID),
    dim = V.Dim(writ),
    money = money,
    cells = {
      status = status, name = V.Name(writ), zone = ns.Writs:ZoneText(writ.zone) or U.Color(U.COLOR.dim, "?"), rep = rep,
      writ = writText, item = itemText, total = totalText,
      rpg = c.repPerGold and ("%.0f"):format(c.repPerGold) or "", age = AgeText(c.oldest),
    },
    sort = {
      status = statusSort, name = writ.name and U.LocalItemName(ns.Items:GetID(writ.name), writ.name) or "~", zone = writ.zone or "~", rep = repValue,
      writ = c.carried and 0 or (c.writPrice or math.huge), item = c.missingQty == 0 and 0 or (c.itemMissing or math.huge),
      total = c.complete and c.total or math.huge, rpg = c.complete and c.repPerGold or -1, age = c.oldest or 0,
    },
    tiebreak = writ.name or tostring(writ.itemID),
    items = { name = writ.itemID, writ = writ.itemID, item = c.itemID },
    onEnter = function(frame) V.Tooltip(frame, writ) end,
    onLeave = function() GameTooltip:Hide() end,
    onClick = function(frame, _, _, itemID)
      if IsShiftKeyDown() or IsControlKeyDown() or IsAltKeyDown() then V.Click(frame, writ, itemID) else AT.BuyDialog:Open("writ", writ) end
    end,
  }
end

-- The Forged Delivery Receipt route, as a row to compare with the writs: a receipt (Favor) on the
-- cheapest empty crate on the AH gives 50 reputation, with no daily limit.
local function ReceiptTooltip(owner)
  GameTooltip:SetOwner(owner, "ANCHOR_RIGHT")
  GameTooltip:AddLine(U.LocalItemName(ns.Data.SUPPLY.receipt, "Forged Delivery Receipt"), 1, 0.82, 0)
  ns.UI.CrateView.AddReceiptDetails(GameTooltip)
  GameTooltip:AddLine(L["Click: buy the cheapest crate (prices are searched again first)."], 0.5, 0.5, 0.5)
  GameTooltip:Show()
end

local function ReceiptGroup()
  local info = ns.Reputation:GetFactionInfo()
  if not info then return nil end
  local P, S = ns.Pricing, ns.Data.SUPPLY
  local crateID, price, t = ns.Crates:CheapestCrate()
  local rep = ns.Writs:ReceiptRep()
  local friendly = ns.Reputation:MeetsStanding("Friendly")
  local receiptName = U.LocalItemName(S.receipt, "Forged Delivery Receipt")
  local money, itemText = {}, U.Color(U.COLOR.dim, L["scan the AH"])
  if crateID and price then
    itemText = U.IconText(crateID, 14)
    money.item, money.total = P:Cell(price, t), P:Cell(price, t)
  end
  local rpg = price and price > 0 and rep / (price / 10000) or nil
  local held = ns.Inventory:BagCount(S.receipt)
  local row = {
    icon = U.ItemIcon(S.receipt),
    dim = not friendly,
    money = money,
    cells = {
      status = held > 0 and U.Color(U.COLOR.green, held) or "",
      name = U.Color(U.COLOR.white, receiptName) .. U.Color(U.COLOR.gray, " + " .. L["empty crate"]),
      zone = U.MapName(info.mapID) or info.camp, rep = U.Color(U.COLOR.green, "+" .. rep),
      writ = U.IconText(S.receipt, 14) .. " " .. U.Favor(S.receiptFavor), item = itemText,
      total = price and "" or U.Color(U.COLOR.dim, "?"), rpg = rpg and ("%.0f"):format(rpg) or "", age = AgeText(t),
    },
    sort = { status = held, name = receiptName, zone = "", rep = rep, writ = 0, item = price or math.huge,
      total = price or math.huge, rpg = rpg or -1, age = t or 0 },
    tiebreak = "receipt",
    items = { writ = S.receipt, item = crateID },
    onEnter = function(frame) ReceiptTooltip(frame) end,
    onLeave = function() GameTooltip:Hide() end,
    onClick = function(_, _, _, itemID)
      if IsShiftKeyDown() then
        if itemID or crateID then W.ShiftClickItem(itemID or crateID) end
      else
        AT.BuyDialog:Open("receipt", S)
      end
    end,
  }
  local sep = U.Color(U.COLOR.dim, "  -  ")
  local title = U.Color(U.COLOR.gold, receiptName) .. sep .. U.Color(U.COLOR.green, L["%d rep per empty crate, no daily limit"]:format(rep))
  if not friendly then title = title .. sep .. U.Color(U.COLOR.red, L["needs %s"]:format(U.StandingLabel("Friendly"))) end
  return { key = "receipt", title = title, rows = { row } }
end
AT.ReceiptGroup = ReceiptGroup

function Craftsman:Refresh()
  if not self.table then return end
  local st = self.state
  local writs = self:Visible()
  local groups = ns.Writs:Group(writs, st.group or "zone")
  local out, repTotal = {}, 0
  if self:ShowsReceipt() then out[#out + 1] = ReceiptGroup() end -- the receipt route, above the writs
  for _, g in ipairs(groups) do
    local rows = {}
    for _, writ in ipairs(g.writs) do
      rows[#rows + 1] = CraftsmanRow(writ)
      if ns.Writs:CanDeliver(writ) then repTotal = repTotal + (ns.Writs:GetRep(writ) or 0) end
    end
    out[#out + 1] = { key = g.key, title = g.title and ns.UI.WritView.GroupTitle(g, st.group) or nil, rows = rows }
  end
  self.table:SetGroups(out)
  self.summary:SetText((L["%d writs shown, %s rep from those you can still deliver"]):format(#writs, U.Color(U.COLOR.green, "+" .. U.Commas(repTotal))))
  self.top:Update()
end

---------------------------------------------------------------------------
-- Waylaid panel
---------------------------------------------------------------------------
local Waylaid = { id = "waylaid", title = L["Waylaid"] }

local WAYLAID_COLUMNS = {
  { key = "status", title = "", width = 26, align = "CENTER" },
  { key = "name", title = L["Crate"], width = 110 },
  { key = "favor", title = L["Favor"], width = 46, align = "RIGHT", number = true, tooltip = L["Merchant's Favor for the sealed crate. Grey: not confirmed yet."] },
  { key = "coin", title = L["Coin"], width = 70, align = "RIGHT", money = true },
  { key = "crate", title = L["Crate"], width = 105, align = "RIGHT", money = true, tooltip = L["Cheapest listing of this crate type (blank if you carry one)."] },
  { key = "bundle", title = L["Cheapest bundle"], width = 90, tooltip = L["The bundle that costs least to finish, counting what you have."] },
  { key = "bundleCost", title = L["Bundle"], width = 90, align = "RIGHT", money = true },
  { key = "total", title = L["Total"], width = 92, align = "RIGHT", money = true, tooltip = L["Crate (if not carried) + cheapest bundle."] },
  { key = "perFavor", title = L["Per Favor"], width = 70, align = "RIGHT", money = true, tooltip = L["Total divided by the crate's Merchant's Favor."] },
  { key = "age", title = L["Prices"], width = 0, align = "RIGHT" },
}

function Waylaid:Create(parent)
  self.state = ns.db.window.ahCratesFilter or {}
  ns.db.window.ahCratesFilter = self.state
  self.top = TopBar(parent, function() return self:RefreshIDs() end)
  self.top:SetPoint("TOPLEFT", 6, -6)
  self.top:SetPoint("TOPRIGHT", -6, -6)
  local filters = ns.UI.CrateView.FilterBar(parent, self.state, function() self:Refresh() end)
  filters:SetPoint("TOPLEFT", self.top, "BOTTOMLEFT", 0, -4)
  filters:SetPoint("TOPRIGHT", self.top, "BOTTOMRIGHT", 0, -4)
  self.note = W.Text(parent, "GameFontDisableSmall", NOTE)
  self.note:SetPoint("BOTTOMLEFT", 8, 6)
  self.note:SetPoint("BOTTOMRIGHT", -8, 6)
  self.collapsed = ns.db.window.ahCratesCollapsed or {}
  ns.db.window.ahCratesCollapsed = self.collapsed
  self.table = W.Table(parent, WAYLAID_COLUMNS, { name = "AH waylaid", sortKey = "perFavor", collapsed = self.collapsed, emptyText = L["No crates match these filters."] })
  self.table:SetPoint("TOPLEFT", filters, "BOTTOMLEFT", 0, -4)
  self.table:SetPoint("BOTTOMRIGHT", -6, 22)
end

function Waylaid:RefreshIDs()
  local ids, seen = {}, {}
  local function Add(id) if id and not seen[id] then seen[id] = true; ids[#ids + 1] = id end end
  for _, crate in ipairs(ns.UI.CrateView.Filter(self.state)) do
    local st = ns.Crates:Status(crate)
    if st.unfilled == 0 then Add(ns.Items:GetID(crate.name)) end
    for i, o in ipairs(st.options) do
      if o.state ~= "full" and not o.unusable then Add(o.itemID or ns.Items:GetID(crate.options[i].name)) end
    end
    if #ids >= 120 then break end
  end
  return ids
end

local function WaylaidRow(crate, st)
  local CV = ns.UI.CrateView
  local P = ns.Pricing
  local cost = ns.Crates:Cost(crate, st)
  local status, statusSort = CV.Status(st)
  local carried = st.unfilled > 0 or st.sealed > 0
  local money = { coin = { crate.silver } }
  local crateText = cost.crateID and U.IconText(cost.crateID, 14) or ""
  if carried then
    crateText = crateText .. " " .. U.Color(U.COLOR.green, L["in bags"])
  elseif cost.cratePrice then
    money.crate = P:Cell(cost.cratePrice, cost.age)
  else
    crateText = crateText .. " " .. P:Format(nil, cost.age)
  end
  local i = cost.cheapestMissingIndex
  local bundleText, bundleCost, oldest = U.Color(U.COLOR.dim, L["scan the AH"]), nil, nil
  if st.state == "full" or st.state == "sealed" then
    local best = crate.options[st.bestIndex]
    bundleText = U.IconText(st.options[st.bestIndex].itemID, 14) .. " " .. U.Color(U.COLOR.green, L["%d %s (have)"]:format(best.qty, U.LocalItemName(st.options[st.bestIndex].itemID, best.name)))
    bundleCost = 0
  elseif i then
    local opt, o = crate.options[i], st.options[i]
    local color = o.state == "partial" and U.COLOR.yellow or U.COLOR.white
    bundleText = U.IconText(o.itemID, 14) .. " " .. U.Color(color, ("%d %s"):format(opt.qty, U.LocalItemName(o.itemID, opt.name)) .. (o.have > 0 and (" (%d)"):format(o.have) or ""))
    bundleCost = cost.cheapestMissing
    oldest = cost.options[i].age
  end
  local total
  if bundleCost then
    total = bundleCost
    if not carried then
      if cost.cratePrice then total = total + cost.cratePrice else total = nil end
    end
  end
  local rec = cost.crateID and P:Get(cost.crateID)
  if not carried and rec and rec.t and (not oldest or rec.t < oldest) then oldest = rec.t end
  local bundleCostText = ""
  if bundleCost == 0 then
    bundleCostText = U.Color(U.COLOR.green, L["have it"])
  elseif bundleCost then
    money.bundleCost = P:Cell(bundleCost, oldest, i and cost.options[i].enough)
  end
  if total and total > 0 then
    money.total = P:Cell(total, oldest)
    money.perFavor = P:Cell(total / crate.favor, oldest)
  end
  return {
    icon = CV.Icon(crate),
    money = money,
    cells = {
      status = status, name = CV.Name(crate), favor = CV.Favor(crate), coin = "",
      crate = crateText, bundle = bundleText, bundleCost = bundleCostText,
      total = total and (total == 0 and U.Color(U.COLOR.green, "nothing") or "") or U.Color(U.COLOR.dim, "?"),
      perFavor = "",
      age = AgeText(oldest),
    },
    sort = {
      status = statusSort, name = CV.NameSort(crate), favor = crate.favor, coin = crate.silver,
      crate = carried and 0 or (cost.cratePrice or math.huge), bundle = st.bestRatio,
      bundleCost = bundleCost or math.huge, total = total or math.huge,
      perFavor = total and (total / crate.favor) or math.huge, age = oldest or 0,
    },
    tiebreak = crate.short,
    items = { name = cost.crateID, crate = cost.crateID, bundle = i and st.options[i].itemID or (st.bestIndex and st.options[st.bestIndex].itemID) },
    onEnter = function(frame) CV.Tooltip(frame, crate) end,
    onLeave = function() GameTooltip:Hide() end,
    onClick = function(_, _, _, itemID)
      if IsShiftKeyDown() then
        local id = itemID or ns.Items:GetID(crate.name)
        if id then W.ShiftClickItem(id) end
      else
        AT.BuyDialog:Open("crate", crate)
      end
    end,
  }
end

function Waylaid:Refresh()
  if not self.table then return end
  local crates = ns.UI.CrateView.Filter(self.state)
  self.table:SetGroups(ns.UI.CrateView.Groups(crates, WaylaidRow))
  self.top:Update()
end

defs = { Craftsman, Waylaid }
AT.defs = defs

---------------------------------------------------------------------------
-- Tabs on the auction house window
---------------------------------------------------------------------------
local SIDE_TAB_WIDTH, SIDE_TAB_HEIGHT, SIDE_TAB_GAP, SIDE_TAB_TOP = 116, 30, 4, -60
local ICONS = { craftsman = "Interface\\Icons\\INV_Scroll_03", waylaid = "Interface\\Icons\\INV_Crate_02" }

local ours = {}   -- our own frames, skipped when looking through the AH window's frames
local hooked = {} -- tab buttons whose clicks hide our panel
local loggedLayout

-- Every frame inside the AH window (depth-limited), except ours.
local function ForEachDescendant(frame, depth, fn)
  for _, child in ipairs({ frame:GetChildren() }) do
    if not ours[child] then
      fn(child, depth)
      if depth < 3 then ForEachDescendant(child, depth + 1, fn) end
    end
  end
end

-- Buttons hanging below the AH window's bottom edge: Blizzard's tabs and other addons' tabs.
local function BottomTabs()
  local out = {}
  local bottom = host:GetBottom()
  if not bottom then return out end
  ForEachDescendant(host, 1, function(f)
    if f.IsObjectType and f:IsObjectType("Button") and f:IsShown() then
      local _, cy = f:GetCenter()
      if cy and cy < bottom and cy > bottom - 60 then out[#out + 1] = f end
    end
  end)
  return out
end

-- Clicking any other tab brings that tab's view back, so our panel goes away.
local function HookTabs()
  local list = {}
  if type(host.Tabs) == "table" then
    for _, t in ipairs(host.Tabs) do list[#list + 1] = t end
  end
  for _, t in ipairs(BottomTabs()) do list[#list + 1] = t end
  for _, t in ipairs(list) do
    if not hooked[t] and not ours[t] and t.HookScript then
      hooked[t] = true
      t:HookScript("OnClick", function() AT:Show(nil) end)
    end
  end
end

-- Put our panel above whatever the AH window (or an addon) is showing.
local function RaisePanel(p)
  local top = host:GetFrameLevel() or 1
  ForEachDescendant(host, 1, function(f, depth)
    if depth <= 2 and f:IsShown() then
      local level = f:GetFrameLevel()
      if level and level > top then top = level end
    end
  end)
  p:SetFrameLevel(math.min(top + 10, 9000))
end

local function Describe(f)
  local name = f.GetName and f:GetName()
  local text = f.GetText and f:GetText()
  local function n(v)
    if U.IsSecret(v) then return "<secret>" end
    return v and tostring(math.floor(v + 0.5)) or "?"
  end
  if U.IsSecret(text) then text = nil end
  return ("%s%s x %s..%s y %s..%s level %s"):format(name or "(unnamed)",
    type(text) == "string" and text ~= "" and (" '" .. ns.CleanText(text) .. "'") or "",
    n(f:GetLeft()), n(f:GetRight()), n(f:GetBottom()), n(f:GetTop()), tostring(f:GetFrameLevel()))
end

-- Write where everything sits to the log (only when it changed, unless forced).
local function LogLayout(force)
  if not host then return end
  local lines = { "AH window " .. Describe(host) .. " strata " .. tostring(host.GetFrameStrata and host:GetFrameStrata()) }
  local blizzard = {}
  if type(host.Tabs) == "table" then
    for _, t in ipairs(host.Tabs) do
      blizzard[t] = true
      lines[#lines + 1] = "  Blizzard tab " .. Describe(t)
    end
  end
  for _, t in ipairs(BottomTabs()) do
    if not blizzard[t] then
      local parent = t:GetParent()
      lines[#lines + 1] = "  other tab " .. Describe(t) .. " parent " .. tostring(parent and parent.GetName and parent:GetName())
    end
  end
  local right = host:GetRight()
  if right then
    ForEachDescendant(host, 1, function(f, depth)
      local l = f:IsShown() and f:GetLeft()
      if depth <= 2 and l and l >= right - 2 then lines[#lines + 1] = "  right of the window: " .. Describe(f) end
    end)
  end
  for _, def in ipairs(defs) do
    if tabs[def.id] then lines[#lines + 1] = "  our tab " .. Describe(tabs[def.id]) end
  end
  local sig = table.concat(lines, "\n")
  if force or sig ~= loggedLayout then
    loggedLayout = sig
    for _, line in ipairs(lines) do ns:Log("UI", line) end
  end
end

-- An empty display mode: Blizzard's SetDisplayMode hides all of its own views for it, keeps its
-- state consistent, and its tabs switch back as usual when clicked.
local OUR_MODE = {}
local savedMode

local function BlizzardViews(show)
  if not (integrated and host == AuctionHouseFrame and host.SetDisplayMode and host.GetDisplayMode) then return end
  local current = host:GetDisplayMode()
  if show then
    if current ~= OUR_MODE then return end -- the user already switched to something else
    local mode = savedMode or (AuctionHouseFrameDisplayMode and AuctionHouseFrameDisplayMode.Buy)
    if mode then
      local ok, err = pcall(host.SetDisplayMode, host, mode)
      if not ok then ns:Log("W", "couldn't restore the AH view: " .. tostring(err)) end
    end
  else
    if current ~= OUR_MODE then savedMode = current end
    local ok, err = pcall(host.SetDisplayMode, host, OUR_MODE)
    if not ok then ns:Log("W", "couldn't hide the AH view: " .. tostring(err)) end
    if PanelTemplates_SetTab then pcall(PanelTemplates_SetTab, host, 0) end -- no Blizzard tab looks selected
  end
end

-- Shift-click on an item in our tabs: back to Blizzard's Buy view, searching that name (as a
-- shift-click on an item in your bags does).
function AT:SearchFor(name)
  if not (name and integrated and host == AuctionHouseFrame and host:IsShown() and host.SetSearchText) then return false end
  local buyMode = AuctionHouseFrameDisplayMode and AuctionHouseFrameDisplayMode.Buy
  local mode = host.GetDisplayMode and host:GetDisplayMode()
  local inBuy = mode == buyMode or (AuctionHouseFrameDisplayMode and (mode == AuctionHouseFrameDisplayMode.ItemBuy or mode == AuctionHouseFrameDisplayMode.CommoditiesBuy))
  if activeID or not inBuy then
    local buyTab = host.BuyTab or _G.AuctionHouseFrameBuyTab
    if buyTab and buyTab.Click then
      buyTab:Click() -- Blizzard's own tab switch; our tab hook hides our panel
    else
      AT:Show(nil, true)
      if buyMode then pcall(host.SetDisplayMode, host, buyMode) end
    end
  end
  if activeID then AT:Show(nil) end
  if not host:SetSearchText(name) then return false end
  local bar = host.SearchBar
  if bar and bar.SearchButton and bar.SearchButton.Click then
    bar.SearchButton:Click()
  elseif bar and bar.StartSearch then
    bar:StartSearch()
  end
  ns:Log("AH", "searching the AH for " .. name)
  return true
end

-- id = nil closes our panel. restore = put Blizzard's previous view back (our tab clicked again).
function AT:Show(id, restore)
  local wasOpen = activeID ~= nil
  activeID = id
  if id then BlizzardViews(false) elseif wasOpen and restore then BlizzardViews(true) end
  for _, def in ipairs(defs) do
    local p = panels[def.id]
    if p then
      if def.id == id and integrated then RaisePanel(p) end
      p:SetShown(def.id == id)
    end
    local tab = tabs[def.id]
    if tab and tab.SetSelected then tab:SetSelected(def.id == id) end
    if def.id == id then def:Refresh() end
  end
  ns.AH:SetPaused(id == nil)
end

local function SideTab(parent, name, def, onClick)
  local b = W.TabButton(parent, def.title, onClick, name)
  b:SetSize(SIDE_TAB_WIDTH, SIDE_TAB_HEIGHT)
  local icon = b:CreateTexture(nil, "ARTWORK")
  icon:SetSize(20, 20)
  icon:SetPoint("LEFT", 6, 0)
  icon:SetTexture(ICONS[def.id])
  local fs = b.GetFontString and b:GetFontString()
  if fs then
    fs:ClearAllPoints()
    fs:SetPoint("LEFT", icon, "RIGHT", 6, 0)
  end
  return b
end

-- A column outside the window's right edge, below the title bar.
local function PlaceTabs()
  if not integrated then return end
  local prev
  for _, def in ipairs(defs) do
    local tab = tabs[def.id]
    tab:ClearAllPoints()
    if prev then
      tab:SetPoint("TOPLEFT", prev, "BOTTOMLEFT", 0, -SIDE_TAB_GAP)
    else
      tab:SetPoint("TOPLEFT", host, "TOPRIGHT", -1, SIDE_TAB_TOP)
    end
    prev = tab
  end
end

function AT:Setup()
  if host then return end
  host = AuctionHouseFrame or AuctionFrame
  if not host then return end
  integrated = (host == AuctionHouseFrame)

  local parent = host
  if not integrated then
    -- docked window beside the AH
    container = CreateFrame("Frame", "HCraftAHDock", host)
    container:SetSize(860, 520)
    container:SetPoint("TOPLEFT", host, "TOPRIGHT", 6, 0)
    W.Skin(container)
    local title = W.Text(container, "GameFontNormal", ns.title)
    title:SetPoint("TOPLEFT", 10, -8)
    parent = container
    ours[container] = true
  end

  for i, def in ipairs(defs) do
    local p = CreateFrame("Frame", nil, parent)
    if integrated then
      p:SetPoint("TOPLEFT", host, "TOPLEFT", 4, -24)
      p:SetPoint("BOTTOMRIGHT", host, "BOTTOMRIGHT", -4, 4)
      p:SetFrameLevel(host:GetFrameLevel() + 40)
    else
      p:SetPoint("TOPLEFT", container, "TOPLEFT", 4, -60)
      p:SetPoint("BOTTOMRIGHT", container, "BOTTOMRIGHT", -4, 4)
    end
    W.Skin(p, { 0.03, 0.03, 0.04, 1 }, { 0.3, 0.3, 0.34, 1 })
    p:EnableMouse(true) -- don't let clicks reach the frames underneath
    p:Hide()
    ours[p] = true
    def:Create(p)
    panels[def.id] = p

    local function Click()
      if integrated then HookTabs() end -- catch tabs other addons added after the AH opened
      if activeID == def.id then AT:Show(nil, true) else AT:Show(def.id) end
    end
    local tab
    if integrated then
      tab = SideTab(host, "HCraftAHTab" .. i, def, Click)
    else
      tab = W.TabButton(container, def.title, Click, "HCraftAHTab" .. i)
      tab:SetPoint("TOPLEFT", container, "TOPLEFT", 10 + (i - 1) * 130, -30)
    end
    ours[tab] = true
    tabs[def.id] = tab
  end
  PlaceTabs()
  host:HookScript("OnHide", function() AT:Show(nil) end)
  ns:Log("UI", ("AH tabs set up on %s (%s)"):format(tostring(host:GetName()), integrated and "right-side tabs" or "docked window"))
  if not integrated then
    AT:Show(defs[1].id)
  end
end

ns:Subscribe("AH_OPENED", function()
  ns.After(0, function()
    AT:Setup()
    PlaceTabs()
    if activeID then AT:Show(activeID) end
  end, "AH tabs setup")
  -- sizes and other addons' tabs settle a moment later
  ns.After(0.5, function()
    if integrated and host and host:IsShown() then
      HookTabs()
      LogLayout()
    end
  end, "AH tabs layout")
end)

ns:AddDiagnostic("AH tabs", function()
  if host then LogLayout(true) else ns:Log("UI", "AH tabs: the auction house hasn't been opened this session") end
end)

local refreshQueued
local function QueueRefresh()
  if refreshQueued or not activeID then return end
  refreshQueued = true
  ns.After(0.3, function()
    refreshQueued = false
    if activeID then
      for _, def in ipairs(defs) do
        if def.id == activeID then def:Refresh() end
      end
    end
  end, "AH refresh")
end
for _, msg in ipairs({ "PRICES_UPDATED", "INVENTORY_UPDATED", "WRITS_UPDATED", "CRATES_UPDATED", "ITEM_ID_LEARNED", "AH_QUEUE", "ITEM_NAMES_LOADED" }) do
  ns:Subscribe(msg, QueueRefresh)
end
-- No full scan came (Blizzard's one per 15 minutes went to another addon or character): search
-- the rows on screen instead, so the tab still gets current prices.
ns:Subscribe("AH_FULL_SCAN_FAILED", function()
  for _, def in ipairs(defs) do
    if def.id == activeID and def.RefreshIDs then ns.AH:QueueSearch(def:RefreshIDs()) end
  end
end)
ns:Subscribe("AH_STATUS", function()
  for _, def in ipairs(defs) do
    if def.top and panels[def.id] and panels[def.id]:IsShown() then def.top:Update() end
  end
end)

---------------------------------------------------------------------------
-- Buy dialog. Opens from a row in the Craftsman or Waylaid tab and searches the parts again.
-- Each part has a button with its price on it: Buy Writ / Buy Item, or Buy Crate / Buy Bundle.
-- A click buys at that price at once (ns.Buy); WoW needs one click per purchase. Items sold per
-- auction (writs, gear, crates) are bought one per click, commodities all at once.
---------------------------------------------------------------------------
local BD = { parts = {} }
AT.BuyDialog = BD
local dlg

local PART_LABEL = { writ = L["Writ"], item = L["Item"], crate = L["Crate"], bundle = L["Bundle"] }
local BUY_LABEL = { writ = L["Buy Writ"], item = L["Buy Item"], crate = L["Buy Crate"], bundle = L["Buy Bundle"] }
local BUY_AT = { writ = L["Buy Writ: %s"], item = L["Buy Item: %s"], crate = L["Buy Crate: %s"], bundle = L["Buy Bundle: %s"] }

local function Fresh(itemID)
  local rec = ns.Pricing:Get(itemID)
  return rec and rec.src == "search" and BD.openedAt and rec.t >= BD.openedAt and rec or nil
end

-- What still has to be bought for the writ / crate. Bundles: the cheapest missing one.
function BD:BuildParts()
  local parts, note = {}, nil
  if self.kind == "writ" then
    local writ = self.obj
    local c = ns.Pricing:WritCost(writ)
    if not c.carried then
      parts[#parts + 1] = { key = "writ", itemID = writ.itemID, qty = 1, name = ns.Data.WRIT_PREFIX .. (writ.name or "?") }
    end
    if c.missingQty > 0 then
      if c.itemID then
        parts[#parts + 1] = { key = "item", itemID = c.itemID, qty = c.missingQty, name = writ.name }
      else
        note = L["The crafted item's ID isn't known yet, so it can't be bought here."]
      end
    end
    -- buying still works (for another character, or a Forger's Quill), but say so
    if ns.Writs:IsDone(writ) then
      note = L["You've done this order on this character: it can't be handed in again."]
    elseif not ns.Writs:LevelOK(writ) then
      note = L["This order needs level %d."]:format(ns.Writs:RequiredLevel(writ))
    end
  elseif self.kind == "receipt" then
    -- any empty crate takes a receipt: the cheapest one searched just now, else the cheapest known
    local id = ns.Crates:CheapestCrate(self.openedAt) or ns.Crates:CheapestCrate()
    if id then
      parts[#parts + 1] = { key = "crate", itemID = id, qty = 1, name = U.ItemName(id) or "Waylaid Crate" }
    else
      note = L["No crate is priced yet: press Full scan first."]
    end
  else
    local crate = self.obj
    local st = ns.Crates:Status(crate)
    local cost = ns.Crates:Cost(crate, st)
    if st.unfilled == 0 and st.sealed == 0 then
      if cost.crateID then
        parts[#parts + 1] = { key = "crate", itemID = cost.crateID, qty = 1, name = crate.name }
      else
        note = L["This crate's item ID isn't known yet, so it can't be bought here."]
      end
    end
    if st.state ~= "full" and st.state ~= "sealed" then
      local i = cost.cheapestMissingIndex or st.bestIndex
      local o = i and st.options[i]
      if o and o.itemID then
        parts[#parts + 1] = { key = "bundle", itemID = o.itemID, qty = o.need - o.have, name = crate.options[i].name }
      end
    end
  end
  -- keep what was bought already while the dialog is open
  for _, p in ipairs(parts) do
    local old = self.parts[p.key]
    if old and old.itemID == p.itemID then p.bought, p.spent = old.bought, old.spent end
  end
  self.list = parts
  self.parts = {}
  for _, p in ipairs(parts) do self.parts[p.key] = p end
  self.note = note
end

-- Search again every item this dialog might buy (crates: every bundle, to find the cheapest).
function BD:SearchAll()
  local ids = {}
  if self.kind == "writ" then
    local c = ns.Pricing:WritCost(self.obj)
    ids = { self.obj.itemID, c.missingQty > 0 and c.itemID or nil }
  elseif self.kind == "receipt" then
    -- the crates that were cheapest last time, cheapest first
    local order = {}
    for _, id in ipairs(ns.Crates:EmptyCrateIDs()) do
      local price = ns.Pricing:Cost(id, 1)
      if price then order[#order + 1] = { id = id, cost = price } end
    end
    table.sort(order, function(a, b) return a.cost < b.cost end)
    for i = 1, math.min(8, #order) do ids[#ids + 1] = order[i].id end
  else
    -- the crate first, then bundles cheapest-first (by the last known prices), so the ones that
    -- decide the price are fresh first even if another item is slow to answer
    local st = ns.Crates:Status(self.obj)
    local cost = ns.Crates:Cost(self.obj, st)
    ids[1] = ns.Items:GetID(self.obj.name)
    local order = {}
    for i, o in ipairs(st.options) do
      if o.itemID and not o.unusable then order[#order + 1] = { id = o.itemID, cost = cost.options[i].missing or math.huge } end
    end
    table.sort(order, function(a, b) return a.cost < b.cost end)
    for _, o in ipairs(order) do ids[#ids + 1] = o.id end
  end
  local list = {}
  for _, id in pairs(ids) do if id then list[#list + 1] = id end end
  self.openedAt = U.Now()
  ns.AH:SetPaused(false)
  ns.AH:QueueSearch(list, true)
end

local function Remaining(part) return math.max(0, part.qty - (part.bought or 0)) end

-- Cost of what's still missing, from this dialog's fresh search (nil until it arrives).
function BD:Quote(part)
  if not Fresh(part.itemID) then return nil end
  return ns.Pricing:Cost(part.itemID, Remaining(part))
end

-- What a click on this part's button buys now (see ns.Buy:Offer), or nil and why.
function BD:Offer(part)
  if not part or Remaining(part) == 0 then return nil, "done" end
  if not Fresh(part.itemID) then return nil, "searching" end
  local offer, why = ns.Buy:Offer(part.itemID, Remaining(part))
  if offer then offer.key, offer.name = part.key, part.name end
  return offer, why
end

-- A buy button's click. WoW's purchase call has to come first, straight from the click, so this
-- handler isn't wrapped and changes nothing before it (ns.Buy:Send).
local function BuyClick(self)
  local offer = self.offer
  if offer and not ns.Buy:IsBusy() then ns.Buy:Send(offer) end
end

local function RowEnter(self)
  if not self.itemID then return end
  W.TooltipItem(self, self.itemID, function(tt)
    tt:AddLine(L["Shift-click: search it in Blizzard's Buy tab"], 0.6, 0.6, 0.6)
  end)
end

local function CreateDialog()
  dlg = CreateFrame("Frame", "HCraftBuyDialog", (integrated and host) or UIParent)
  dlg:SetSize(500, 190)
  dlg:SetFrameStrata("DIALOG")
  dlg:SetToplevel(true)
  dlg:SetClampedToScreen(true)
  dlg:EnableMouse(true)
  dlg:SetMovable(true)
  dlg:RegisterForDrag("LeftButton")
  dlg:SetScript("OnDragStart", dlg.StartMoving)
  dlg:SetScript("OnDragStop", dlg.StopMovingOrSizing)
  W.Skin(dlg, { 0.04, 0.04, 0.05, 0.98 }, { 0.6, 0.5, 0.2, 1 })
  tinsert(UISpecialFrames, "HCraftBuyDialog")
  dlg.icon = dlg:CreateTexture(nil, "ARTWORK")
  dlg.icon:SetSize(28, 28)
  dlg.icon:SetPoint("TOPLEFT", 10, -10)
  dlg.title = W.Text(dlg, "GameFontNormal")
  dlg.title:SetPoint("TOPLEFT", dlg.icon, "TOPRIGHT", 8, -2)
  dlg.title:SetPoint("RIGHT", -34, 0)
  dlg.title:SetWordWrap(false)
  dlg.sub = W.Text(dlg, "GameFontHighlightSmall")
  dlg.sub:SetPoint("TOPLEFT", dlg.title, "BOTTOMLEFT", 0, -3)
  W.CloseButton(dlg, function() BD:Close() end)
  dlg.rows = {}
  for i = 1, 2 do
    local r = CreateFrame("Frame", nil, dlg)
    r:SetSize(480, 20)
    r:SetPoint("TOPLEFT", 10, -48 - (i - 1) * 22)
    r:EnableMouse(true)
    r:SetScript("OnEnter", ns.Safe("buy dialog row", RowEnter))
    r:SetScript("OnLeave", function() GameTooltip:Hide() end)
    r:SetScript("OnMouseUp", ns.Safe("buy dialog row", function(self)
      if self.itemID and IsShiftKeyDown() then AT:SearchFor(U.ItemName(self.itemID)) end
    end))
    r.left = W.Text(r, "GameFontHighlight")
    r.left:SetPoint("LEFT", 0, 0)
    r.left:SetWidth(320)
    r.left:SetWordWrap(false)
    r.right = W.Text(r, "GameFontHighlight", nil, "RIGHT")
    r.right:SetPoint("RIGHT", 0, 0)
    r.right:SetWidth(160)
    dlg.rows[i] = r
  end
  dlg.total = W.Text(dlg, "GameFontNormal", nil, "RIGHT")
  dlg.total:SetPoint("TOPRIGHT", -10, -96)
  dlg.status = W.Text(dlg, "GameFontHighlightSmall")
  dlg.status:SetPoint("TOPLEFT", 10, -116)
  dlg.status:SetPoint("RIGHT", -10, 0)
  dlg.status:SetWordWrap(true)
  -- no ns.Safe around these clicks: see BuyClick
  dlg.buyA = W.Button(dlg, "", 160, 26)
  dlg.buyA:SetScript("OnClick", BuyClick)
  dlg.buyA:SetPoint("BOTTOMLEFT", 10, 10)
  dlg.buyB = W.Button(dlg, "", 160, 26)
  dlg.buyB:SetScript("OnClick", BuyClick)
  dlg.buyB:SetPoint("LEFT", dlg.buyA, "RIGHT", 8, 0)
  dlg:SetScript("OnHide", function() if ns.Buy.state == "quoting" then ns.Buy:Cancel() end end)
  dlg:Hide()
  return dlg
end

function BD:Open(kind, obj)
  if not ns.AH:IsOpen() then return end
  dlg = dlg or CreateDialog()
  if not ns.Buy:IsBusy() or ns.Buy.state == "quoting" then ns.Buy:Cancel() end -- clears an old message too
  self.kind, self.obj, self.parts = kind, obj, {}
  dlg:ClearAllPoints()
  if host and host:IsShown() then dlg:SetPoint("TOP", host, "TOP", 0, -80) else dlg:SetPoint("CENTER") end
  if kind == "writ" then
    dlg.icon:SetTexture(U.ItemIcon(obj.itemID))
    dlg.title:SetText(ns.UI.WritView.Name(obj))
  elseif kind == "receipt" then
    dlg.icon:SetTexture(U.ItemIcon(obj.receipt))
    dlg.title:SetText(U.LocalItemName(obj.receipt, "Forged Delivery Receipt") .. U.Color(U.COLOR.gray, " + " .. L["empty crate"]))
  else
    dlg.icon:SetTexture(ns.UI.CrateView.Icon(obj))
    dlg.title:SetText(ns.UI.CrateView.Name(obj))
  end
  dlg.buyA.key = kind == "writ" and "writ" or "crate"
  dlg.buyB.key = kind == "writ" and "item" or "bundle"
  self:SearchAll()
  dlg:Show()
  self:Refresh()
end

function BD:Close()
  if dlg then dlg:Hide() end
end

function BD:IsShown() return dlg and dlg:IsShown() end

function BD:UpdateButton(b, busy)
  local part = self.parts[b.key]
  b.offer = nil
  if not part then b:Hide() return end
  b:Show()
  local text, enabled = BUY_LABEL[b.key], false
  if busy then
    if ns.Buy.offer and ns.Buy.offer.key == b.key then text = L["Buying..."] end
  else
    local offer = self:Offer(part)
    if offer then
      b.offer, enabled = offer, true
      text = BUY_AT[b.key]:format(U.Money(offer.price))
      if offer.auctionID and offer.left > 1 then text = text .. " " .. L["(%d left)"]:format(offer.left) end
    end
  end
  b:SetText(text)
  W.FitButton(b)
  b:SetEnabled(enabled)
end

function BD:Refresh()
  if not self:IsShown() then return end
  self:BuildParts()
  local pending, total, allFresh = 0, 0, true
  for i, r in ipairs(dlg.rows) do
    local part = self.list[i]
    r.itemID = part and part.itemID
    if part then
      r:Show()
      local qtyText = part.qty > 1 and (" x" .. part.qty) or ""
      r.left:SetText(("%s  %s %s%s"):format(U.Color(U.COLOR.gray, PART_LABEL[part.key] or ""), U.IconText(part.itemID, 16), U.LocalItemName(part.itemID, part.name) or "?", qtyText))
      local text
      if Remaining(part) == 0 then
        text = U.ICON_CHECK .. " " .. U.Color(U.COLOR.green, L["bought %s"]:format(U.Money(part.spent or 0)))
      elseif not Fresh(part.itemID) then
        text = U.Color(U.COLOR.gray, L["searching..."])
        allFresh = false
      else
        local cost, enough = self:Quote(part)
        if cost then
          text = U.Money(cost) .. (enough == false and U.Color(U.COLOR.red, L[" (not enough listed)"]) or "")
          total = total + cost
          pending = pending + 1
        else
          text = U.Color(U.COLOR.red, L["none listed"])
        end
      end
      r.right:SetText(text)
    else
      r:Hide()
    end
  end
  dlg.sub:SetText(allFresh and U.Color(U.COLOR.green, L["Prices searched just now"]) or U.Color(U.COLOR.gray, L["Searching current prices..."]))
  dlg.total:SetText(pending > 0 and (L["Total: %s"]:format(U.Money(total))) or "")
  local B = ns.Buy
  local status = self.note and U.Color(U.COLOR.yellow, self.note) or ""
  if B.state ~= "idle" and B.message then
    local color = (B.state == "failed" or B.state == "unknown") and U.COLOR.red
      or (B.state == "repriced" and U.COLOR.orange) or (B.state == "done" and U.COLOR.green) or U.COLOR.white
    status = U.Color(color, B.message)
  end
  if #self.list == 0 and not self.note then status = U.Color(U.COLOR.green, L["You have everything this needs."]) end
  dlg.status:SetText(status)
  local busy = B:IsBusy()
  self:UpdateButton(dlg.buyA, busy)
  self:UpdateButton(dlg.buyB, busy)
end

ns:Subscribe("PRICES_UPDATED", function() if BD:IsShown() then BD:Refresh() end end)
ns:Subscribe("BUY_UPDATE", function() if BD:IsShown() then BD:Refresh() end end)
-- Count a purchase on the dialog's part (the engine works on its own copy, the offer).
ns:Subscribe("BUY_DONE", function(_, o)
  if not BD:IsShown() or not o or not o.key then return end
  local part = BD.parts[o.key]
  if part and part.itemID == o.itemID then
    part.bought = (part.bought or 0) + (o.qty or 1)
    part.spent = (part.spent or 0) + (o.price or 0)
  end
  BD:Refresh()
end)
ns:Subscribe("AH_CLOSED", function() BD:Close() end)
