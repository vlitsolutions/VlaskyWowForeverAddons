-- Craftsman's Writs tab: every order and whether this character has done it (each order once per
-- character), grouped by zone (continent > zone), reputation tier or profession, with filters for
-- reputation, zone, profession and bags.
local _, ns = ...
local L = ns.L
local U, W = ns.U, ns.UI.W

---------------------------------------------------------------------------
-- Shared helpers (also used by the auction house Craftsman tab)
---------------------------------------------------------------------------
local V = {}
ns.UI.WritView = V

function V.Name(writ)
  local name = writ.name and U.LocalItemName(ns.Items:GetID(writ.name), writ.name) or (L["Unknown order #"] .. writ.itemID)
  local color = U.TIER_COLOR[writ.tier or ""] or U.COLOR.white
  local text = U.Color(color, name)
  if (writ.qty or 1) > 1 then text = text .. U.Color(U.COLOR.gray, " x" .. writ.qty) end
  return text
end

function V.Status(writ)
  local W_ = ns.Writs
  local done = W_:IsDone(writ)
  local carried = ns.Inventory:GetWritCount(writ.itemID) > 0
  if done and carried then return U.ICON_CROSS, 2 end -- done already: this copy can't be handed in
  if done then return U.ICON_CHECK, 3 end
  if not W_:LevelOK(writ) then return U.Color(U.COLOR.red, tostring(W_:RequiredLevel(writ))), 4 end -- the level it needs
  if carried then return U.Color(U.COLOR.yellow, "!"), 1 end -- ready to deliver
  return "", 0
end

-- Greyed out: done, or this character's level is too low for it.
function V.Dim(writ)
  return ns.Writs:IsDone(writ) or not ns.Writs:LevelOK(writ)
end

function V.Rep(writ)
  local rep, observed = ns.Writs:GetRep(writ)
  if not rep then return U.Color(U.COLOR.dim, "?"), 0 end
  return U.Color(observed and U.COLOR.green or U.COLOR.white, "+" .. rep), rep
end

function V.Coin(writ)
  local coin, observed = ns.Writs:GetCoin(writ.tier)
  if not coin then return U.Color(U.COLOR.dim, "?"), 0 end
  return U.Color(observed and U.COLOR.white or U.COLOR.gray, U.Money(coin)), coin, { coin, color = observed and U.COLOR.white or U.COLOR.gray }
end

function V.Have(writ)
  local have, id = ns.Writs:HaveItemCount(writ)
  local qty = writ.qty or 1
  local color = have >= qty and U.COLOR.green or (have > 0 and U.COLOR.yellow or U.COLOR.dim)
  local text = U.Color(color, ("%d/%d"):format(math.min(have, 999), qty))
  if not id then return U.Color(U.COLOR.dim, "-"), have end
  return U.IconText(id, 14) .. " " .. text, have
end

function V.Profession(writ)
  if not writ.prof then return U.Color(U.COLOR.dim, "?") end
  return writ.skill and ("%s %d"):format(L[writ.prof], writ.skill) or L[writ.prof]
end

-- Rewards, status on this character and what's left to buy on the AH (with each part priced). Shared by
-- the table row tooltip and the writ item's own tooltip (bags, AH, chat links).
function V.AddDetails(tt, writ)
  local P = ns.Pricing
  local qty = writ.qty or 1
  local rep, _, repSource = ns.Writs:GetRep(writ)
  local coin, coinObserved, n = ns.Writs:GetCoin(writ.tier)
  W.DoubleLine(tt, L["Rewards"], (L["%s rep  +  %s coin"]):format(rep and U.Color(U.COLOR.green, "+" .. rep) or "?", coin and U.Money(coin) or "?"))
  local repText = L["guide value"]
  if repSource == "yours" then
    repText = L["your last writ of this tier"]
  elseif repSource == "bonus" then
    repText = L["guide value %+d%% (your bonus)"]:format(math.floor((ns.Writs:RepBonus() - 1) * 100 + 0.5))
  elseif repSource == "writ" then
    repText = L["your average"]
  end
  tt:AddLine((L["  rep: %s,  coin: %s"]):format(repText,
    coinObserved and (n == 1 and L["your average of %d pouch"] or L["your average of %d pouches"]):format(n) or L["guide estimate"]), 0.6, 0.6, 0.6)
  local spot = ns.Writs:SpotText(writ)
  W.DoubleLine(tt, L["Deliver to"], ("%s, %s"):format(writ.npc or "?", ns.Writs:ZoneText(writ.zone) or "?")
    .. (spot and U.Color(U.COLOR.gray, "  " .. spot) or ""))
  local note = ns.Writs:Note(writ)
  if note then tt:AddLine(note, 1, 0.82, 0.4, true) end

  local done = ns.Writs:IsDone(writ)
  local needLevel = not done and not ns.Writs:LevelOK(writ) and ns.Writs:RequiredLevel(writ)
  local carried = ns.Inventory:GetWritCount(writ.itemID)
  local have = ns.Writs:HaveItemCount(writ)
  local status
  if done then
    status = U.Color(U.COLOR.green, L["done (each order once per character)"])
  elseif needLevel then
    status = U.Color(U.COLOR.red, L["needs level %d"]:format(needLevel))
  elseif carried > 0 and have >= qty then
    status = U.Color(U.COLOR.green, L["ready to deliver"])
  elseif carried > 0 then
    status = U.Color(U.COLOR.yellow, (L["in bags, need %d more"]):format(qty - have))
  else
    status = L["not in your bags"]
  end
  W.DoubleLine(tt, L["Status"], status)
  if done and carried > 0 then
    local S = ns.Data.SUPPLY
    local quills = ns.Inventory:BagCount(S.quill)
    tt:AddLine(L["Use a %s (%s at %s) to rewrite this copy into another random %s order."]:format(
      U.LocalItemName(S.quill, "Forger's Quill"), U.Favor(S.quillFavor), U.StandingLabel("Honored"), U.TIER_NAME[writ.tier] or "")
      .. (quills > 0 and L[" You have %d."]:format(quills) or ""), 0.6, 0.8, 1, true)
  end

  local c = P:WritCost(writ)
  tt:AddLine(" ")
  local scanned = c.oldest or c.itemAge or c.writAge or c.recipeAge
  if not scanned then
    tt:AddLine(L["Auction house: no prices yet. Open the AH and press Full scan."], 0.6, 0.6, 0.6, true)
    return
  end
  local total
  if c.total == 0 and c.complete then
    total = U.Color(U.COLOR.green, L["nothing to buy"])
  elseif c.complete then
    total = U.Money(c.total)
  else
    total = U.Money(c.total) .. U.Color(U.COLOR.gray, L[" + unpriced"])
  end
  tt:AddDoubleLine((L["Cost to finish  (AH %s)"]):format(U.Ago(scanned)), total, 1, 0.82, 0, 1, 1, 1)
  if not c.carried then
    W.DoubleLine(tt, L["  Writ"], P:Format(c.writPrice, c.writAge, c.writEnough))
  end
  local itemName = writ.name and U.LocalItemName(c.itemID, writ.name) or L["Crafted item"]
  if not c.itemID then
    W.DoubleLine(tt, "  " .. itemName, U.Color(U.COLOR.dim, L["not identified yet"]))
  elseif c.missingQty == 0 then
    W.DoubleLine(tt, ("  %s x%d"):format(itemName, qty), U.Color(U.COLOR.green, L["have it"]))
  elseif c.itemMissing then
    W.DoubleLine(tt, ("  %s x%d"):format(itemName, c.missingQty),
      P:Format(c.itemMissing, c.itemAge, c.itemEnough) .. U.Color(U.COLOR.gray, (L["  (%s each)"]):format(U.Money(c.itemMissing / c.missingQty))))
  else
    W.DoubleLine(tt, ("  %s x%d"):format(itemName, c.missingQty), P:Format(nil, c.itemAge))
  end
  if c.recipeID then -- for information: not part of the cost
    W.DoubleLine(tt, L["Recipe"], c.recipeKnown and U.Color(U.COLOR.green, L["known"]) or (P:Format(c.recipePrice, c.recipeAge, c.recipeEnough) .. U.Color(U.COLOR.gray, L[" (not counted)"])))
  end
  if c.repPerGold then W.DoubleLine(tt, L["Rep per gold"], ("%.1f"):format(c.repPerGold)) end
end

function V.Tooltip(owner, writ)
  W.TooltipItem(owner, writ.itemID, function(tt)
    tt:AddLine(L["%s order (%s%s)"]:format(U.TIER_NAME[writ.tier] or L["Unknown tier"], writ.prof and L[writ.prof] or "?",
      writ.skill and (" " .. writ.skill) or ""), 1, 0.82, 0)
    V.AddDetails(tt, writ)
    if writ.questID then tt:AddLine(L["Quest ID "] .. writ.questID, 0.5, 0.5, 0.5) end
    tt:AddLine(L["Shift-click: link or search the AH   Ctrl-click: link the item"], 0.5, 0.5, 0.5)
    tt:AddLine(L["Alt-click: waypoint to the customer"], 0.5, 0.5, 0.5)
  end)
end

-- The writ item's own tooltip, wherever it's shown.
W.OnItemTooltip(function(tt, itemID)
  local writ = ns.Writs and ns.Writs:Get(itemID)
  if not writ then return end
  tt:AddLine(" ")
  tt:AddLine(ns.title .. U.Color(U.COLOR.gray, ("  %s %s"):format(U.TIER_NAME[writ.tier] or "", writ.prof or "")), 1, 0.82, 0)
  V.AddDetails(tt, writ)
end)

-- Shift-click: the item under the cursor (or the writ) into chat, or into the open AH's search.
-- Alt-click: a map pin on the customer.
function V.Click(_, writ, itemID)
  if IsAltKeyDown() then
    ns.Writs:SetWaypoint(writ)
  elseif IsShiftKeyDown() then
    W.ShiftClickItem(itemID or writ.itemID)
  elseif IsControlKeyDown() then
    local id = writ.name and ns.Items:GetID(writ.name)
    if id then W.LinkInChat(id) end
  end
end

-- Filter dropdown option lists
function V.GroupOptions()
  return {
    { value = "zone", text = L["Group: Zone"] },
    { value = "rep", text = L["Group: Reputation"] },
    { value = "prof", text = L["Group: Profession"] },
    { value = "none", text = L["Group: None"] },
  }
end

function V.RepOptions()
  local items = { { value = "all", text = L["Rep: All"] } }
  for _, tier in ipairs({ "J", "E", "A" }) do
    items[#items + 1] = { value = tier, text = L["Rep: %d (%s)"]:format(ns.Data.WRIT_REP[tier], U.TIER_NAME[tier]) }
  end
  return items
end
-- filters saved before 0.5.0 held the reputation (75 / 125 / 200) instead of the tier
local OLD_REP_FILTER = { [75] = "J", [125] = "E", [200] = "A" }

function V.ZoneOptions()
  local items = { { value = "all", text = L["Zone: All"] } }
  local byContinent = {}
  for _, zone in ipairs(ns.Writs:Zones()) do
    local c = ns.Data.ZONE_CONTINENT[zone] or "Unknown zone"
    byContinent[c] = byContinent[c] or {}
    table.insert(byContinent[c], zone)
  end
  for _, c in ipairs({ "Kalimdor", "Eastern Kingdoms", "Unknown zone" }) do
    if byContinent[c] then
      items[#items + 1] = { text = L[c], isTitle = true }
      items[#items + 1] = { value = "continent:" .. c, text = L["All of %s"]:format(L[c]) }
      for _, zone in ipairs(byContinent[c]) do items[#items + 1] = { value = zone, text = ns.Writs:ZoneText(zone) } end
    end
  end
  return items
end

function V.ProfOptions()
  local items = { { value = "all", text = L["Profession: All"] } }
  for _, p in ipairs({ "Alchemy", "Blacksmithing", "Engineering", "Leatherworking", "Tailoring" }) do
    items[#items + 1] = { value = p, text = L[p] }
  end
  return items
end

local function OptionText(options, value, default)
  for _, o in ipairs(options) do
    if o.value == value then return o.text end
  end
  return default
end
V.OptionText = OptionText

-- Group header: "Ashenvale  Kalimdor - 175 rep - 5 writs - to do: +700 rep  1g 20s - 1 done - 1 ready"
-- The "to do" total covers the group's writs this character hasn't done: their reputation and
-- what finishing them would cost on the AH.
function V.GroupTitle(group, mode)
  local done, ready = 0, 0
  local todo, todoRep, todoCost, unpriced = 0, 0, 0, false
  for _, writ in ipairs(group.writs) do
    local isDone = ns.Writs:IsDone(writ)
    if isDone then done = done + 1 end
    if ns.Inventory:GetWritCount(writ.itemID) > 0 and ns.Writs:CanDeliver(writ) then ready = ready + 1 end
    if not isDone then
      todo = todo + 1
      todoRep = todoRep + (ns.Writs:GetRep(writ) or 0)
      local c = ns.Pricing:WritCost(writ)
      todoCost = todoCost + (c.total or 0)
      if not c.complete then unpriced = true end
    end
  end
  local title = (mode == "zone" and group.zone) and ns.Writs:ZoneText(group.zone) or group.title
  local parts = { U.Color(U.COLOR.gold, title) }
  if mode == "zone" and group.continent then parts[#parts + 1] = U.Color(U.COLOR.gray, L[group.continent]) end
  if group.rep and mode ~= "rep" then parts[#parts + 1] = U.Color(U.COLOR.green, L["%d rep"]:format(group.rep)) end
  parts[#parts + 1] = U.Color(U.COLOR.white, (#group.writs == 1 and L["%d writ"] or L["%d writs"]):format(#group.writs))
  if todo > 0 then
    local costText
    if todoCost > 0 then
      costText = U.Money(todoCost) .. (unpriced and U.Color(U.COLOR.gray, " +?") or "")
    elseif unpriced then
      costText = U.Color(U.COLOR.gray, L["cost ?"])
    else
      costText = U.Color(U.COLOR.green, L["nothing to buy"])
    end
    parts[#parts + 1] = U.Color(U.COLOR.green, (L["to do: +%d rep"]):format(todoRep)) .. "  " .. costText
  end
  if done > 0 then parts[#parts + 1] = U.Color(U.COLOR.green, L["%d done"]:format(done)) end
  if ready > 0 then parts[#parts + 1] = U.Color(U.COLOR.yellow, L["%d ready to deliver"]:format(ready)) end
  return table.concat(parts, U.Color(U.COLOR.dim, "  -  "))
end

-- Builds the filter bar shared by both writ views. state is a saved table.
function V.FilterBar(parent, state, onChange, compact)
  if type(state.rep) == "number" then state.rep = OLD_REP_FILTER[state.rep] end
  local bar = CreateFrame("Frame", nil, parent)
  bar:SetHeight(24)
  local k = compact and 0.85 or 1
  local group = W.Dropdown(bar, 150 * k, V.GroupOptions, function(v) state.group = v; onChange() end)
  group:SetPoint("LEFT", 0, 0)
  group:SetValue(state.group or "zone", OptionText(V.GroupOptions(), state.group or "zone", L["Group: Zone"]))
  local rep = W.Dropdown(bar, 160 * k, V.RepOptions, function(v) state.rep = v ~= "all" and v or nil; onChange() end)
  rep:SetPoint("LEFT", group, "RIGHT", 4, 0)
  rep:SetValue(state.rep or "all", OptionText(V.RepOptions(), state.rep or "all", L["Rep: All"]))
  local zone = W.Dropdown(bar, 180 * k, V.ZoneOptions, function(v, text) state.zone = v ~= "all" and v or nil; state.zoneText = text; onChange() end)
  zone:SetPoint("LEFT", rep, "RIGHT", 4, 0)
  zone:SetValue(state.zone or "all", state.zone and (state.zoneText or state.zone) or L["Zone: All"])
  local prof = W.Dropdown(bar, 150 * k, V.ProfOptions, function(v) state.prof = v ~= "all" and v or nil; onChange() end)
  prof:SetPoint("LEFT", zone, "RIGHT", 4, 0)
  prof:SetValue(state.prof or "all", state.prof and L[state.prof] or L["Profession: All"])
  local search = W.SearchBox(bar, 120 * k, function(text) state.search = text; onChange() end)
  search:SetPoint("LEFT", prof, "RIGHT", 6, 0)
  search:SetText(state.search or "")
  bar.search = search
  return bar
end

function V.FilterChecks(parent, state, onChange)
  local bar = CreateFrame("Frame", nil, parent)
  bar:SetHeight(22)
  local hide = W.Check(bar, L["Hide done"], function(v) state.hideDone = v; onChange() end)
  hide:SetPoint("LEFT", 0, 0)
  hide:SetChecked(state.hideDone and true or false)
  local bags = W.Check(bar, L["Only writs in my bags"], function(v) state.inBags = v; onChange() end)
  bags:SetPoint("LEFT", hide, "RIGHT", hide.label:GetStringWidth() + 16, 0)
  bags:SetChecked(state.inBags and true or false)
  bar.lastCheck = bags
  return bar
end

---------------------------------------------------------------------------
-- The tab
---------------------------------------------------------------------------
local Tab = { id = "writs", title = L["Craftsman's Writs"] }

local COLUMNS = {
  { key = "status", title = "", width = 26, align = "CENTER", tooltip = L["Check: done on this character (each order once). !: in your bags, ready. Cross: done, but you carry a copy (sell it, or use a Forger's Quill). Red number: the level this order needs."] },
  { key = "name", title = L["Order"], width = 230 },
  { key = "prof", title = L["Profession"], width = 120 },
  { key = "npc", title = L["Customer"], width = 150 },
  { key = "zone", title = L["Zone"], width = 130 },
  { key = "rep", title = L["Rep"], width = 50, align = "RIGHT", number = true, tooltip = L["Green: what this character got for its last writ of that tier. White: guide value, with your reputation bonus once you have one."] },
  { key = "coin", title = L["Coin"], width = 92, align = "RIGHT", money = true, tooltip = L["Average coin pouch money for this tier. Grey: guide estimate."] },
  { key = "have", title = L["Item"], width = 56, align = "CENTER", number = true, tooltip = L["Crafted item in bags (and bank): have / need."] },
  { key = "bags", title = L["Writ"], width = 38, align = "CENTER", number = true, tooltip = L["Copies of this writ in your bags."] },
  { key = "cost", title = L["AH cost"], width = 0, align = "RIGHT", money = true, tooltip = L["What you'd still pay on the AH: the writ (if you don't carry it) and the missing items. Grey = old prices; * = not enough listed; + = something isn't priced."] },
}

function Tab:Create(parent)
  self.state = ns.db.window.writsFilter or {}
  ns.db.window.writsFilter = self.state
  self.state.group = self.state.group or "zone"
  local function Changed() self:Refresh() end

  local filters = V.FilterBar(parent, self.state, Changed)
  filters:SetPoint("TOPLEFT", 0, 0)
  filters:SetPoint("TOPRIGHT", 0, 0)
  local checks = V.FilterChecks(parent, self.state, Changed)
  checks:SetPoint("TOPLEFT", filters, "BOTTOMLEFT", 0, -4)
  checks:SetPoint("TOPRIGHT", filters, "BOTTOMRIGHT", 0, -4)

  self.summary = W.Text(parent, "GameFontHighlightSmall")
  self.summary:SetPoint("TOPRIGHT", checks, "TOPRIGHT", 0, -4)
  self.summary:SetJustifyH("RIGHT")

  self.collapsed = ns.db.window.writsCollapsed or {}
  ns.db.window.writsCollapsed = self.collapsed
  self.table = W.Table(parent, COLUMNS, { name = "writs", sortKey = "name", collapsed = self.collapsed, emptyText = L["No writs match these filters."] })
  self.table:SetPoint("TOPLEFT", checks, "BOTTOMLEFT", 0, -4)
  self.table:SetPoint("BOTTOMRIGHT", 0, 0)
end

local function Row(writ)
  local status, statusSort = V.Status(writ)
  local rep, repValue = V.Rep(writ)
  local coin, coinValue, coinCell = V.Coin(writ)
  local have, haveValue = V.Have(writ)
  local c = ns.Pricing:WritCost(writ)
  local carried = ns.Inventory:GetWritCount(writ.itemID)
  local cost, costCell = "", nil
  if c.total == 0 and c.complete then
    cost = U.Color(U.COLOR.green, L["nothing to buy"])
  elseif c.total > 0 then
    costCell = ns.Pricing:Cell(c.total, c.oldest, nil, (not c.complete) and "+" or nil)
  else
    cost = U.Color(U.COLOR.dim, L["scan the AH"])
  end
  return {
    writ = writ,
    dim = V.Dim(writ),
    icon = U.ItemIcon(writ.itemID),
    money = { coin = coinCell, cost = costCell },
    cells = {
      status = status,
      name = V.Name(writ),
      prof = V.Profession(writ),
      npc = writ.npc or U.Color(U.COLOR.dim, "?"),
      zone = ns.Writs:ZoneText(writ.zone) or U.Color(U.COLOR.dim, "?"),
      rep = rep, coin = coinCell and "" or coin, have = have,
      bags = carried > 0 and tostring(carried) or "",
      cost = cost,
    },
    sort = {
      status = statusSort, name = writ.name and U.LocalItemName(ns.Items:GetID(writ.name), writ.name) or "~", prof = writ.prof and L[writ.prof] or "~", npc = writ.npc or "~",
      zone = writ.zone or "~", rep = repValue, coin = coinValue, have = haveValue, bags = carried,
      cost = (c.complete and c.total) or math.huge,
    },
    tiebreak = writ.name or tostring(writ.itemID),
    items = { have = c.itemID },
    onEnter = function(frame) V.Tooltip(frame, writ) end,
    onLeave = function() GameTooltip:Hide() end,
    onClick = function(frame, _, _, itemID) V.Click(frame, writ, itemID) end,
  }
end

function Tab:Refresh()
  if not self.table then return end
  local st = self.state
  local writs = ns.Writs:Filter({ rep = st.rep, zone = st.zone, prof = st.prof, inBags = st.inBags, hideDone = st.hideDone, search = st.search })
  local groups = ns.Writs:Group(writs, st.group or "zone")
  local out = {}
  for _, g in ipairs(groups) do
    local rows = {}
    for _, writ in ipairs(g.writs) do rows[#rows + 1] = Row(writ) end
    out[#out + 1] = { key = g.key, title = g.title and V.GroupTitle(g, st.group) or nil, rows = rows }
  end
  self.table:SetGroups(out)
  local s = ns.Writs:Summary()
  local text = (L["Showing %d   |   Done: %s of %s   |   Today: %s (%s)   |   Ready in bags: %s (%s)"]):format(
    #writs, U.Color(U.COLOR.green, s.done), s.total,
    U.Color(U.COLOR.green, s.doneToday), U.Color(U.COLOR.green, L["+%d rep"]:format(s.repToday)),
    U.Color(U.COLOR.yellow, s.ready), U.Color(U.COLOR.yellow, L["+%d rep"]:format(s.readyRep)))
  if s.containers > 0 then
    text = text .. "   |   " .. L["Containers: %s (%s)"]:format(U.Color(U.COLOR.green, s.containers),
      U.Color(U.COLOR.green, L["+%d rep"]:format(s.containerRep)))
  end
  self.summary:SetText(text)
end

ns.UI.RegisterTab(Tab)
