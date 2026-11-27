-- Two extra auction house tabs, "Craftsman" and "Waylaid", in a column on the AH window's right
-- side, so they can't collide with Blizzard's or other addons' tabs along the bottom (Auctionator
-- adds several). Our tabs and panels are our own frames: we never write to Blizzard's AH frames,
-- we only hook the bottom tabs' clicks to hide our panel again.
-- Without the modern AuctionHouseFrame the panels dock beside the AH window instead.
local _, ns = ...
local U, W = ns.U, ns.UI.W

local AT = {}
ns.UI.AuctionTabs = AT

local host, integrated, container
local defs, tabs, panels = {}, {}, {}
local activeID
AT.tabs, AT.panels = tabs, panels -- read by /vcomm diag and the tests

---------------------------------------------------------------------------
-- Shared top bar: Full scan / Refresh shown / Stop + status
---------------------------------------------------------------------------
local function TopBar(parent, getRefreshIDs)
  local bar = CreateFrame("Frame", nil, parent)
  bar:SetHeight(24)
  local full = W.Button(bar, "Full scan", 110, 22, function()
    local ok, why = ns.AH:StartFullScan()
    if not ok and why then ns.AH:SetStatus(why) end
  end)
  full:SetPoint("LEFT", 0, 0)
  full:SetScript("OnEnter", function(self)
    GameTooltip:SetOwner(self, "ANCHOR_TOP")
    GameTooltip:SetText("Full scan", 1, 0.82, 0)
    GameTooltip:AddLine("Reads every auction once and keeps prices for all writ items, recipes, crates and bundle materials. It also finds item IDs for things the addon hasn't seen yet. Blizzard allows one full scan every 15 minutes.", 1, 1, 1, true)
    GameTooltip:Show()
  end)
  full:SetScript("OnLeave", function() GameTooltip:Hide() end)
  local refresh = W.Button(bar, "Refresh shown", 120, 22, function()
    local ids = getRefreshIDs()
    if ns.AH:IsManualMode() then
      ns.AH:QueueSearch(ids)
      ns.AH:Pump(true) -- one search per click
    else
      local added = ns.AH:QueueSearch(ids)
      if added == 0 then ns.AH:SetStatus("Nothing to refresh: run a full scan first so item IDs are known.") end
    end
  end)
  refresh:SetPoint("LEFT", full, "RIGHT", 4, 0)
  refresh:SetScript("OnEnter", function(self)
    GameTooltip:SetOwner(self, "ANCHOR_TOP")
    GameTooltip:SetText("Refresh shown", 1, 0.82, 0)
    GameTooltip:AddLine("Searches the rows you can see one item at a time for current listings (well under Blizzard's 100 searches a minute). Use it right before buying: listings sell and prices change.", 1, 1, 1, true)
    GameTooltip:Show()
  end)
  refresh:SetScript("OnLeave", function() GameTooltip:Hide() end)
  local stop = W.Button(bar, "Stop", 60, 22, function() ns.AH:ClearQueue() end)
  stop:SetPoint("LEFT", refresh, "RIGHT", 4, 0)
  local status = W.Text(bar, "GameFontHighlightSmall")
  status:SetPoint("LEFT", stop, "RIGHT", 10, 0)
  status:SetPoint("RIGHT", bar, "RIGHT", 0, 0)
  status:SetWordWrap(false)
  bar.full, bar.status = full, status

  function bar:Update()
    local wait = ns.AH:FullScanCooldown()
    if wait > 0 then
      full:SetText("Full scan " .. U.Duration(wait))
      full:SetEnabled(false)
    else
      full:SetText("Full scan")
      full:SetEnabled(ns.AH:IsOpen())
    end
    local text = ns.AH:GetStatus()
    if text == "" then
      text = "Last full scan: " .. U.Ago(ns.Pricing:LastFullScan())
    end
    local q = ns.AH:QueueLength()
    if q > 0 then text = text .. U.Color(U.COLOR.gray, ("   (%d queued)"):format(q)) end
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
  if not t then return U.Color(U.COLOR.dim, "not scanned") end
  local fresh = ns.Pricing:Freshness(t)
  local color = fresh == "old" and U.COLOR.red or (fresh == "stale" and U.COLOR.gray or U.COLOR.white)
  return U.Color(color, U.Ago(t))
end

local NOTE = "Prices are a snapshot: listings can sell or change before you buy. Refresh right before buying. Red = older than a day; * = fewer listed than you need."

---------------------------------------------------------------------------
-- Craftsman panel
---------------------------------------------------------------------------
local Craftsman = { id = "craftsman", title = "Craftsman" }

local CRAFTSMAN_COLUMNS = {
  { key = "status", title = "", width = 24, align = "CENTER" },
  { key = "name", title = "Order", width = 190 },
  { key = "zone", title = "Turn-in zone", width = 120 },
  { key = "rep", title = "Rep", width = 42, align = "RIGHT" },
  { key = "writ", title = "Writ", width = 70, align = "RIGHT", tooltip = "Cheapest listing of the writ itself (blank if you carry one)." },
  { key = "item", title = "Item", width = 78, align = "RIGHT", tooltip = "Cheapest way to buy the crafted item(s) you're missing." },
  { key = "recipe", title = "Recipe", width = 70, align = "RIGHT", tooltip = "Cheapest recipe listing, or 'known'." },
  { key = "total", title = "You pay", width = 78, align = "RIGHT", tooltip = "Writ (if not carried) + missing items + recipe (if not known)." },
  { key = "rpg", title = "Rep/g", width = 46, align = "RIGHT", tooltip = "Reputation per gold spent." },
  { key = "age", title = "Prices", width = 0, align = "RIGHT" },
}

function Craftsman:Create(parent)
  self.state = ns.db.window.ahWritsFilter or { group = "zone" }
  ns.db.window.ahWritsFilter = self.state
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
    emptyText = "No writs match these filters." })
  self.table:SetPoint("TOPLEFT", checks, "BOTTOMLEFT", 0, -4)
  self.table:SetPoint("BOTTOMRIGHT", -6, 22)
end

function Craftsman:Visible()
  local st = self.state
  return ns.Writs:Filter({ rep = st.rep, zone = st.zone, prof = st.prof, inBags = st.inBags, hideDone = st.hideDone, search = st.search })
end

function Craftsman:RefreshIDs()
  local ids, seen = {}, {}
  local function Add(id) if id and not seen[id] then seen[id] = true; ids[#ids + 1] = id end end
  for _, writ in ipairs(self:Visible()) do
    local c = ns.Pricing:WritCost(writ)
    if not c.carried then Add(writ.itemID) end
    if c.missingQty > 0 then Add(c.itemID) end
    if c.recipeID and not c.recipeKnown then Add(c.recipeID) end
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
  local writText = c.carried and U.Color(U.COLOR.green, "in bags") or P:Format(c.writPrice, c.writAge)
  local itemText
  if not c.itemID then itemText = U.Color(U.COLOR.dim, "unknown ID")
  elseif c.missingQty == 0 then itemText = U.Color(U.COLOR.green, "have it")
  else itemText = P:Format(c.itemMissing, c.itemAge, c.itemEnough) end
  local recipeText = ""
  if c.recipeID then
    recipeText = c.recipeKnown and U.Color(U.COLOR.green, "known") or P:Format(c.recipePrice, c.recipeAge)
  end
  local totalText = c.complete and U.Money(c.total) or (c.total > 0 and (U.Money(c.total) .. U.Color(U.COLOR.gray, "+?")) or U.Color(U.COLOR.dim, "?"))
  return {
    icon = U.ItemIcon(writ.itemID),
    cells = {
      status = status, name = V.Name(writ), zone = writ.zone or U.Color(U.COLOR.dim, "?"), rep = rep,
      writ = writText, item = itemText, recipe = recipeText, total = totalText,
      rpg = c.repPerGold and ("%.0f"):format(c.repPerGold) or "", age = AgeText(c.oldest),
    },
    sort = {
      status = statusSort, name = writ.name or "~", zone = writ.zone or "~", rep = repValue,
      writ = c.carried and 0 or (c.writPrice or math.huge), item = c.missingQty == 0 and 0 or (c.itemMissing or math.huge),
      recipe = c.recipeKnown and 0 or (c.recipePrice or math.huge), total = c.complete and c.total or math.huge,
      rpg = c.complete and c.repPerGold or -1, age = c.oldest or 0,
    },
    tiebreak = writ.name or tostring(writ.itemID),
    onEnter = function(frame) V.Tooltip(frame, writ) end,
    onLeave = function() GameTooltip:Hide() end,
    onClick = function(frame) V.Click(frame, writ) end,
  }
end

function Craftsman:Refresh()
  if not self.table then return end
  local st = self.state
  local writs = self:Visible()
  local groups = ns.Writs:Group(writs, st.group or "zone")
  local out, repTotal = {}, 0
  for _, g in ipairs(groups) do
    local rows = {}
    for _, writ in ipairs(g.writs) do
      rows[#rows + 1] = CraftsmanRow(writ)
      repTotal = repTotal + (ns.Writs:GetRep(writ) or 0)
    end
    out[#out + 1] = { key = g.key, title = g.title and ns.UI.WritView.GroupTitle(g, st.group) or nil, rows = rows }
  end
  self.table:SetGroups(out)
  self.summary:SetText(("%d writs shown, %s rep if you delivered them all"):format(#writs, U.Color(U.COLOR.green, "+" .. U.Commas(repTotal))))
  self.top:Update()
end

---------------------------------------------------------------------------
-- Waylaid panel
---------------------------------------------------------------------------
local Waylaid = { id = "waylaid", title = "Waylaid" }

local WAYLAID_COLUMNS = {
  { key = "status", title = "", width = 34, align = "CENTER" },
  { key = "name", title = "Crate", width = 160 },
  { key = "favor", title = "Favor", width = 42, align = "RIGHT" },
  { key = "coin", title = "Coin", width = 48, align = "RIGHT" },
  { key = "crate", title = "Crate", width = 68, align = "RIGHT", tooltip = "Cheapest listing of this crate type (blank if you carry one)." },
  { key = "bundle", title = "Cheapest bundle", width = 150, tooltip = "The bundle that costs least to finish, counting what you have." },
  { key = "bundleCost", title = "Bundle", width = 70, align = "RIGHT" },
  { key = "total", title = "Total", width = 72, align = "RIGHT", tooltip = "Crate (if not carried) + cheapest bundle." },
  { key = "perFavor", title = "Per Favor", width = 62, align = "RIGHT" },
  { key = "age", title = "Prices", width = 0, align = "RIGHT" },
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
  self.table = W.Table(parent, WAYLAID_COLUMNS, { name = "AH waylaid", sortKey = "perFavor", collapsed = self.collapsed, emptyText = "No crates match these filters." })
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
      if o.state ~= "full" then Add(o.itemID or ns.Items:GetID(crate.options[i].name)) end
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
  local crateText = carried and U.Color(U.COLOR.green, "in bags") or P:Format(cost.cratePrice, cost.age)
  local i = cost.cheapestMissingIndex
  local bundleText, bundleCost, oldest = U.Color(U.COLOR.dim, "scan the AH"), nil, nil
  if st.state == "full" or st.state == "sealed" then
    local best = crate.options[st.bestIndex]
    bundleText = U.Color(U.COLOR.green, ("%d %s (have)"):format(best.qty, best.name))
    bundleCost = 0
  elseif i then
    local opt, o = crate.options[i], st.options[i]
    local color = o.state == "partial" and U.COLOR.yellow or U.COLOR.white
    bundleText = U.Color(color, ("%d %s"):format(opt.qty, opt.name) .. (o.have > 0 and (" (%d)"):format(o.have) or ""))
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
  return {
    icon = CV.Icon(crate),
    cells = {
      status = status, name = CV.Name(crate, st), favor = CV.Favor(crate), coin = U.Money(crate.silver),
      crate = crateText, bundle = bundleText,
      bundleCost = bundleCost and (bundleCost == 0 and U.Color(U.COLOR.green, "0") or P:Format(bundleCost, oldest, i and cost.options[i].enough)) or "",
      total = total and U.Money(total) or U.Color(U.COLOR.dim, "?"),
      perFavor = total and U.Money(total / crate.favor) or "",
      age = AgeText(oldest),
    },
    sort = {
      status = statusSort, name = crate.short, favor = crate.favor, coin = crate.silver,
      crate = carried and 0 or (cost.cratePrice or math.huge), bundle = st.bestRatio,
      bundleCost = bundleCost or math.huge, total = total or math.huge,
      perFavor = total and (total / crate.favor) or math.huge, age = oldest or 0,
    },
    tiebreak = crate.short,
    onEnter = function(frame) CV.Tooltip(frame, crate) end,
    onLeave = function() GameTooltip:Hide() end,
    onClick = function()
      local id = ns.Items:GetID(crate.name)
      if IsShiftKeyDown() and id then W.LinkInChat(id) end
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

function AT:Show(id)
  activeID = id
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
    container = CreateFrame("Frame", "VlaskyCommerceAHDock", host)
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
      if activeID == def.id then AT:Show(nil) else AT:Show(def.id) end
    end
    local tab
    if integrated then
      tab = SideTab(host, "VlaskyCommerceAHTab" .. i, def, Click)
    else
      tab = W.TabButton(container, def.title, Click, "VlaskyCommerceAHTab" .. i)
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
for _, msg in ipairs({ "PRICES_UPDATED", "INVENTORY_UPDATED", "WRITS_UPDATED", "ITEM_ID_LEARNED", "AH_QUEUE" }) do
  ns:Subscribe(msg, QueueRefresh)
end
ns:Subscribe("AH_STATUS", function()
  for _, def in ipairs(defs) do
    if def.top and panels[def.id] and panels[def.id]:IsShown() then def.top:Update() end
  end
end)
