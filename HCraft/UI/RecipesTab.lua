-- Recipes tab: the Merchant's Favor recipes per profession and what each one makes (hover the
-- recipe for its tooltip, "Creates" for the made item's). Every recipe opens like an accordion
-- (click it): its reagents with need / have / AH price, the mats total, the recipe's own AH
-- price and its vendor. Grouped by reputation gate, skill bracket or the made item's slot.
local _, ns = ...
local U, W = ns.U, ns.UI.W

local Tab = { id = "recipes", title = "Recipes" }

local GATES = { "Neutral", "Friendly", "Honored", "Revered", "Exalted" }
local GATE_ORDER = {}
for i, g in ipairs(GATES) do GATE_ORDER[g] = i end

-- A recipe that needs skill 75 is learnable at the Apprentice cap, so it counts as 1-75.
local BRACKETS = { { 75, "Apprentice (1-75)" }, { 150, "Journeyman (75-150)" }, { 225, "Expert (150-225)" }, { 300, "Artisan (225-300)" } }
local function Bracket(skill)
  if not skill then return 9, "Skill not known" end
  for i, b in ipairs(BRACKETS) do
    if skill <= b[1] then return i, b[2] end
  end
  return 5, "Above 300"
end

local COLUMNS = {
  { key = "status", title = "", width = 26, align = "CENTER", tooltip = "Check: you know it. Coin: you can buy it now (reputation and Favor). Lock: reputation too low." },
  { key = "name", title = "Recipe", width = 230, expander = true, tooltip = "Click a recipe to open it: reagents, AH prices, vendor. Shift-click an item: link it, or search it on the open auction house." },
  { key = "creates", title = "Creates", width = 200, tooltip = "What the recipe makes. Hover it for the item's tooltip." },
  { key = "prof", title = "Profession", width = 96 },
  { key = "skill", title = "Skill", width = 40, align = "CENTER", number = true },
  { key = "level", title = "Lvl", width = 34, align = "CENTER", number = true, tooltip = "Required level of the crafted item." },
  { key = "cost", title = "Favor", width = 60, align = "RIGHT", number = true },
  { key = "rep", title = "Needs", width = 72, align = "CENTER", tooltip = "Reputation the vendor wants. Grey: from the guide or the price, not the vendor's tooltip." },
  { key = "mats", title = "AH price", width = 96, align = "RIGHT", money = true, sortable = false, tooltip = "Open a recipe (click it) to see its reagents' AH prices, the mats for one craft and the recipe's own price. + = some reagents aren't priced." },
  { key = "source", title = "", width = 0, tooltip = "Where the recipe list comes from: your vendor scan, the built-in scan, or the guide." },
}

local GROUP_OPTIONS = {
  { value = "rep", text = "Group: Reputation" },
  { value = "skill", text = "Group: Skill" },
  { value = "slot", text = "Group: Item slot" },
}

local function ProfOptions()
  local items = { { value = "all", text = "Profession: All" } }
  for _, p in ipairs(ns.Data.PROFESSIONS) do items[#items + 1] = { value = p, text = p } end
  return items
end

function Tab:Create(parent)
  self.state = ns.db.window.recipesFilter or {}
  ns.db.window.recipesFilter = self.state
  self.state.group = self.state.group or "rep"
  local bar = CreateFrame("Frame", nil, parent)
  bar:SetHeight(24)
  bar:SetPoint("TOPLEFT", 0, 0)
  bar:SetPoint("TOPRIGHT", 0, 0)
  local prof = W.Dropdown(bar, 150, ProfOptions, function(v) self.state.prof = v ~= "all" and v or nil; self:Refresh() end)
  prof:SetPoint("LEFT", 0, 0)
  prof:SetValue(self.state.prof or "all", self.state.prof or "Profession: All")
  local group = W.Dropdown(bar, 140, function() return GROUP_OPTIONS end, function(v) self.state.group = v; self:Refresh() end)
  group:SetPoint("LEFT", prof, "RIGHT", 4, 0)
  group:SetValue(self.state.group, ns.UI.WritView.OptionText(GROUP_OPTIONS, self.state.group, "Group: Reputation"))
  local buyable = W.Check(bar, "Can buy now", function(v) self.state.buyable = v; self:Refresh() end)
  buyable:SetPoint("LEFT", group, "RIGHT", 8, 0)
  buyable:SetChecked(self.state.buyable and true or false)
  local hideKnown = W.Check(bar, "Hide known", function(v) self.state.hideKnown = v; self:Refresh() end)
  hideKnown:SetPoint("LEFT", buyable, "RIGHT", buyable.label:GetStringWidth() + 12, 0)
  hideKnown:SetChecked(self.state.hideKnown and true or false)
  local reagents = W.Check(bar, "Open all", function(v)
    self.state.expandAll = v
    self.table.expandAll = v and true or false
    wipe(self.expanded)
    self:Refresh()
  end)
  reagents:SetPoint("LEFT", hideKnown, "RIGHT", hideKnown.label:GetStringWidth() + 12, 0)
  reagents:SetChecked(self.state.expandAll and true or false)
  local search = W.SearchBox(bar, 140, function(text) self.state.search = text; self:Refresh() end)
  search:SetPoint("LEFT", reagents, "RIGHT", reagents.label:GetStringWidth() + 12, 0)
  search:SetText(self.state.search or "")
  -- what each recipe makes: item IDs for the Creates column (and AH prices of the made items)
  local identify = W.Button(bar, "Find made items", 112, 20, function()
    if ns.RecipeInfo:Identify() then self:SetIdentifying(true) end
  end)
  identify:SetPoint("RIGHT", 0, 0)
  identify:SetScript("OnEnter", function(b)
    GameTooltip:SetOwner(b, "ANCHOR_BOTTOMLEFT")
    GameTooltip:SetText("Find made items", 1, 1, 1)
    GameTooltip:AddLine("Looks up the item every recipe makes, so Creates shows it and the auction house can price it. It only loads item data (about a minute); /hcraft identify does the same.", 0.8, 0.8, 0.8, true)
    local _, known, total = ns.RecipeInfo:MissingCreated()
    W.DoubleLine(GameTooltip, "Known now", ("%d of %d recipes"):format(known, total))
    GameTooltip:Show()
  end)
  identify:SetScript("OnLeave", function() GameTooltip:Hide() end)
  self.identify = identify
  ns:Subscribe("IDENTIFY_STARTED", function() self:SetIdentifying(true) end)

  self.summary = W.Text(parent, "GameFontHighlightSmall")
  self.summary:SetPoint("TOPLEFT", bar, "BOTTOMLEFT", 2, -6)
  self.summary:SetPoint("TOPRIGHT", bar, "BOTTOMRIGHT", 0, -6)
  self.collapsed = ns.db.window.recipesCollapsed or {}
  ns.db.window.recipesCollapsed = self.collapsed
  self.expanded = ns.db.window.recipesExpanded or {}
  ns.db.window.recipesExpanded = self.expanded
  self.table = W.Table(parent, COLUMNS, { name = "recipes", sortKey = "skill", collapsed = self.collapsed, expanded = self.expanded,
    emptyText = "No recipes match these filters." })
  self.table.expandAll = self.state.expandAll and true or false
  self.table:SetPoint("TOPLEFT", bar, "BOTTOMLEFT", 0, -24)
  self.table:SetPoint("BOTTOMRIGHT", 0, 0)
end

function Tab:SetIdentifying(busy)
  local b = self.identify
  if not b then return end
  b:SetText(busy and "Looking..." or "Find made items")
  if busy then b:Disable() else b:Enable() end
end

local function ItemText(itemID, name, count)
  local q = itemID and U.ItemQuality(itemID)
  local text = (itemID and (U.IconText(itemID, 14) .. " ") or "") .. U.Color(q and U.QUALITY_COLOR[q] or U.COLOR.white, name or (itemID and U.ItemName(itemID)) or "?")
  if count and count > 1 then text = text .. U.Color(U.COLOR.gray, " x" .. count) end
  return text
end

local function HaveText(have, need)
  local color = have >= need and U.COLOR.green or (have > 0 and U.COLOR.yellow or U.COLOR.red)
  return U.Color(U.COLOR.gray, "need ") .. U.Color(U.COLOR.white, need) .. U.Color(U.COLOR.gray, "   have ") .. U.Color(color, have)
end

-- The reagents' AH cost for one craft: copper, oldest price time, enough, number not priced.
local function MatsCost(reagents)
  local total, oldest, enough, unpriced = 0, nil, true, 0
  for _, g in ipairs(reagents or {}) do
    local c, e, t
    if g.id then c, e, t = ns.Pricing:Cost(g.id, g.n) end
    if c then
      total = total + c
      if t and (not oldest or t < oldest) then oldest = t end
      if e == false then enough = false end
    else
      unpriced = unpriced + 1
    end
  end
  return total, oldest, enough, unpriced
end

local INDENT = "        "

local function Shift(itemID)
  return function()
    if IsShiftKeyDown() and itemID then W.ShiftClickItem(itemID) end
  end
end

-- What opens under a recipe: its reagents, the mats for one craft, the recipe's AH price, its vendor.
local function DetailRows(prof, r, reagents)
  local rows = {}
  for _, g in ipairs(reagents or {}) do
    local have = g.id and ns.Inventory:Count(g.id) or 0
    local cost, enough, t
    if g.id then cost, enough, t = ns.Pricing:Cost(g.id, g.n) end
    rows[#rows + 1] = {
      cells = {
        name = INDENT .. ItemText(g.id, g.name),
        creates = HaveText(have, g.n),
        mats = cost and "" or (g.id and ns.Pricing:Format(nil, t) or U.Color(U.COLOR.dim, "item not known yet")),
      },
      money = { mats = cost and ns.Pricing:Cell(cost, t, enough) or nil },
      sort = {}, item = g.id,
      onEnter = function(frame)
        GameTooltip:SetOwner(frame, "ANCHOR_RIGHT")
        GameTooltip:SetText(g.name or "?", 1, 1, 1)
        GameTooltip:AddLine("The client hasn't told us this item's ID yet.", 0.6, 0.6, 0.6, true)
        GameTooltip:Show()
      end,
      onLeave = function() GameTooltip:Hide() end,
      onClick = Shift(g.id),
    }
  end
  if reagents and #reagents > 0 then
    local mats, oldest, enough, unpriced = MatsCost(reagents)
    rows[#rows + 1] = {
      cells = {
        name = INDENT .. U.Color(U.COLOR.gold, "Mats for one craft"),
        creates = unpriced > 0 and U.Color(U.COLOR.gray, ("%d not priced"):format(unpriced)) or "",
        mats = mats > 0 and "" or U.Color(U.COLOR.dim, "not priced"),
      },
      money = { mats = mats > 0 and ns.Pricing:Cell(mats, oldest, enough, unpriced > 0 and "+" or nil) or nil },
      sort = {},
    }
  else
    rows[#rows + 1] = {
      cells = { name = INDENT .. U.Color(U.COLOR.dim, "Reagents not known yet: they're read from the recipe after login, at the vendor, or from your profession window.") },
      sort = {},
    }
  end
  local price, enough, t
  if r.itemID then price, enough, t = ns.Pricing:Cost(r.itemID, 1) end
  rows[#rows + 1] = {
    cells = {
      name = INDENT .. (r.itemID and (U.IconText(r.itemID, 14) .. " ") or "") .. U.Color(U.COLOR.white, "This recipe on the AH"),
      mats = price and "" or (r.itemID and ns.Pricing:Format(nil, t) or U.Color(U.COLOR.dim, "?")),
    },
    money = { mats = price and ns.Pricing:Cell(price, t, enough) or nil },
    sort = {}, item = r.itemID,
    onClick = Shift(r.itemID),
  }
  local fi = ns.Reputation:GetFactionInfo()
  if fi then
    rows[#rows + 1] = {
      cells = { name = INDENT .. U.Color(U.COLOR.gray, ("Sold by %s at %s for %s"):format(fi.vendors[prof] or "?", fi.camp or "the camp", r.cost and U.Favor(r.cost) or "?")) },
      sort = {},
    }
  end
  return rows
end

local GetItemInfo = (C_Item and C_Item.GetItemInfo) or GetItemInfo
local function RequiredLevel(itemID)
  if not itemID or not GetItemInfo then return nil end
  local ok, _, _, _, _, minLevel = pcall(GetItemInfo, itemID)
  return ok and type(minLevel) == "number" and minLevel > 0 and minLevel or nil
end

local SOURCE_TEXT = { vendor = "vendor scan", builtin = "built-in scan", guide = "guide" }

local function Row(r, prof, favor)
  local RI = ns.RecipeInfo
  local known = r.known
  local repOK = ns.Reputation:MeetsStanding(r.rep)
  local affordable = repOK and favor and r.cost and favor >= r.cost
  local status, sortStatus
  if known then
    status, sortStatus = U.ICON_CHECK, 3
  elseif affordable then
    status, sortStatus = "|TInterface\\MoneyFrame\\UI-GoldIcon:12:12|t", 2
  elseif not repOK then
    status, sortStatus = "|TInterface\\PetBattles\\PetBattle-LockIcon:12:12|t", 0
  else
    status, sortStatus = "", 1
  end
  local createdID, createdName, enchant = RI:Created(prof, r.name)
  local reagents, info = RI:Reagents(prof, r.name)
  local creates
  if createdID then
    creates = ItemText(createdID, createdName, info and info.count)
  elseif enchant then
    creates = U.Color(U.COLOR.gray, "enchant (no item)")
  else
    creates = U.Color(U.COLOR.dim, (createdName or "?") .. "  (not identified yet)")
  end
  local repColor = repOK and U.COLOR.green or U.COLOR.red
  if r.repSource ~= "vendor" then repColor = repOK and "70b070" or "b06060" end
  local source = SOURCE_TEXT[r.source] or r.source or ""
  if r.scanned then source = source .. " " .. U.Ago(r.scanned) end
  local level = r.level or RequiredLevel(createdID)
  return {
    recipe = r, known = known, affordable = affordable,
    icon = r.itemID and U.ItemIcon(r.itemID) or 134939,
    cells = {
      status = status,
      name = U.Color(known and U.COLOR.gray or U.COLOR.white, r.name),
      creates = creates,
      prof = prof,
      skill = r.skill and tostring(r.skill) or "",
      level = level and tostring(level) or "",
      cost = r.cost and U.Favor(r.cost) or "?",
      rep = U.Color(repColor, r.rep or "Neutral"),
      mats = "",
      source = U.Color(U.COLOR.gray, source),
    },
    sort = {
      status = sortStatus, name = r.name, creates = createdName or r.name, prof = prof, skill = r.skill or 0,
      level = level or 0, cost = r.cost or 0, rep = GATE_ORDER[r.rep or "Neutral"] or 1, source = r.scanned or 0,
    },
    tiebreak = r.name,
    hasReagents = reagents and #reagents > 0 or false,
    makesItem = not enchant, made = createdID ~= nil,
    -- hover: the recipe's own tooltip, and the made item's over "Creates"
    item = r.itemID,
    items = { creates = createdID },
    children = DetailRows(prof, r, reagents),
    expandKey = RI.Key(prof, r.name),
    onEnter = function(frame) -- only when the recipe item isn't identified (else its own tooltip shows)
      GameTooltip:SetOwner(frame, "ANCHOR_RIGHT")
      GameTooltip:SetText(r.fullName or r.name, 1, 1, 1)
      W.DoubleLine(GameTooltip, "Merchant's Favor", r.cost and U.Favor(r.cost) or "?")
      W.DoubleLine(GameTooltip, "Needs", (r.rep or "Neutral") .. (repOK and "  - you have it" or "  - not yet"))
      GameTooltip:AddLine("This recipe's item isn't identified yet: open the vendor once to load the exact list.", 0.6, 0.6, 0.6, true)
      GameTooltip:Show()
    end,
    onLeave = function() GameTooltip:Hide() end,
    onClick = function(_, _, _, itemID)
      if IsShiftKeyDown() then W.ShiftClickItem(itemID or r.itemID) end
    end,
  }
end

-- key, title, order, profession (nil = not split by profession)
local function GroupOf(mode, prof, r, allProfs)
  if mode == "skill" then
    local i, label = Bracket(r.skill)
    return (allProfs and (prof .. ":") or "") .. "skill" .. i, allProfs and (prof .. "  -  " .. label) or label, i, allProfs and prof or nil
  elseif mode == "slot" then
    local key, label, order = ns.RecipeInfo:Slot(prof, r.name)
    return "slot:" .. key, label, order, nil -- one "Feet" group for every profession
  end
  local gate = r.rep or "Neutral"
  return (allProfs and (prof .. ":") or "") .. gate, allProfs and (prof .. "  -  " .. gate) or gate, GATE_ORDER[gate] or 9, allProfs and prof or nil
end

local PROF_ORDER = {}

function Tab:Refresh()
  if not self.table then return end
  local st = self.state
  local mode = st.group or "rep"
  local favor = ns.Reputation:GetFavor()
  local search = st.search and st.search ~= "" and st.search:lower() or nil
  local groups, byKey = {}, {}
  local sources, shown, withReagents, made, makesItems = {}, 0, 0, 0, 0
  local profs = st.prof and { st.prof } or ns.Data.PROFESSIONS
  for i, p in ipairs(ns.Data.PROFESSIONS) do PROF_ORDER[p] = i end
  for _, prof in ipairs(profs) do
    local recipes, _, source = ns.Vendor:GetRecipes(prof)
    sources[source] = (sources[source] or 0) + 1
    for _, r in ipairs(recipes) do
      local row = Row(r, prof, favor)
      local keep = true
      if st.hideKnown and row.known then keep = false end
      if keep and st.buyable and not row.affordable then keep = false end
      if keep and search then
        local hay = (r.name or ""):lower()
        local created = row.sort.creates and tostring(row.sort.creates):lower() or ""
        if not hay:find(search, 1, true) and not created:find(search, 1, true) then keep = false end
      end
      if keep then
        local key, title, order, gprof = GroupOf(mode, prof, r, not st.prof)
        local g = byKey[key]
        if not g then
          g = { key = "recipes:" .. mode .. ":" .. key, title = title, rows = {}, order = order, prof = gprof, gate = r.rep, favorLeft = 0, known = 0 }
          byKey[key] = g
          groups[#groups + 1] = g
        end
        g.rows[#g.rows + 1] = row
        if row.known then g.known = g.known + 1 else g.favorLeft = g.favorLeft + (r.cost or 0) end
        shown = shown + 1
        if row.hasReagents then withReagents = withReagents + 1 end
        if row.makesItem then
          makesItems = makesItems + 1
          if row.made then made = made + 1 end
        end
      end
    end
  end
  table.sort(groups, function(a, b)
    if a.prof ~= b.prof then return (PROF_ORDER[a.prof or ""] or 0) < (PROF_ORDER[b.prof or ""] or 0) end
    if a.order ~= b.order then return a.order < b.order end
    return tostring(a.title) < tostring(b.title)
  end)
  local dash = U.Color(U.COLOR.dim, "  -  ")
  for _, g in ipairs(groups) do
    local parts = { U.Color(U.COLOR.gold, g.title), U.Color(U.COLOR.white, #g.rows .. (#g.rows == 1 and " recipe" or " recipes")) }
    if g.known > 0 then parts[#parts + 1] = U.Color(U.COLOR.green, g.known .. " known") end
    if mode == "rep" then
      local ok = ns.Reputation:MeetsStanding(g.gate or "Neutral")
      parts[#parts + 1] = ok and U.Color(U.COLOR.green, "unlocked") or U.Color(U.COLOR.red, "needs " .. (g.gate or "?"))
    end
    if g.favorLeft > 0 then parts[#parts + 1] = U.Color(U.COLOR.gray, "the rest: ") .. U.Favor(g.favorLeft) end
    g.title = table.concat(parts, dash)
  end
  self.table.expandAll = st.expandAll and true or false
  self.table:SetGroups(groups)
  local d = ns.Reputation:Get()
  local lists = {}
  for _, src in ipairs({ "vendor", "builtin", "guide" }) do
    if sources[src] then lists[#lists + 1] = ("%d %s"):format(sources[src], src == "vendor" and "from your scans" or (src == "builtin" and "built in" or "from the guide")) end
  end
  local madeText = ("%d of %d know what they make"):format(made, makesItems)
  if made < makesItems then madeText = U.Color(U.COLOR.gray, madeText) end
  self.summary:SetText(("Merchant's Favor: %s   |   Standing: %s   |   %d recipes shown, %d with reagents, %s   |   Vendor lists: %s"):format(
    favor and U.Favor(favor) or "?", U.Color(U.COLOR.gold, d and d.standing or "Neutral"), shown, withReagents, madeText, table.concat(lists, ", ")))
  self:SetIdentifying(ns.RecipeInfo.identifying)
end

ns.UI.RegisterTab(Tab)
