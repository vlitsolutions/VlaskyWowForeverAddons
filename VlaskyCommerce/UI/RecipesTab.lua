-- Recipes tab: the Merchant's Favor recipes per profession, what each one makes, and its
-- reagents (click a row: need / have / AH price, hover for the item). Grouped by reputation
-- gate, skill bracket or the made item's slot.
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
  { key = "name", title = "Recipe", width = 220, expander = true, tooltip = "Click a recipe to show its reagents. Shift-click an item: link it, or search it on the open auction house." },
  { key = "creates", title = "Creates", width = 200, tooltip = "What the recipe makes. Hover it for the item's tooltip." },
  { key = "prof", title = "Profession", width = 96 },
  { key = "skill", title = "Skill", width = 40, align = "CENTER" },
  { key = "level", title = "Lvl", width = 34, align = "CENTER", tooltip = "Required level of the crafted item." },
  { key = "cost", title = "Favor", width = 60, align = "RIGHT" },
  { key = "rep", title = "Needs", width = 72, align = "CENTER", tooltip = "Reputation the vendor wants. Grey: from the guide or the price, not the vendor's tooltip." },
  { key = "mats", title = "Mats (AH)", width = 96, align = "RIGHT", money = true, tooltip = "The reagents for one craft at auction house prices. + = some reagents aren't priced (vendor items, or not scanned)." },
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
  local reagents = W.Check(bar, "Show all reagents", function(v)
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

local function ReagentRows(reagents)
  local rows = {}
  for _, g in ipairs(reagents) do
    local have = g.id and ns.Inventory:Count(g.id) or 0
    local cost, enough, t
    if g.id then cost, enough, t = ns.Pricing:Cost(g.id, g.n) end
    rows[#rows + 1] = {
      cells = {
        name = "        " .. ItemText(g.id, g.name),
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
      onClick = function()
        if IsShiftKeyDown() and g.id then W.ShiftClickItem(g.id) end
      end,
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
  local mats, matsT, matsEnough, unpriced = MatsCost(reagents)
  local matsCell, matsText = nil, ""
  if reagents and #reagents > 0 then
    if mats > 0 then
      matsCell = ns.Pricing:Cell(mats, matsT, matsEnough, unpriced > 0 and "+" or nil)
    else
      matsText = U.Color(U.COLOR.dim, "not priced")
    end
  else
    matsText = U.Color(U.COLOR.dim, "reagents ?")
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
      mats = matsText,
      source = U.Color(U.COLOR.gray, source),
    },
    money = { mats = matsCell },
    sort = {
      status = sortStatus, name = r.name, creates = createdName or r.name, prof = prof, skill = r.skill or 0,
      level = level or 0, cost = r.cost or 0, rep = GATE_ORDER[r.rep or "Neutral"] or 1,
      mats = (reagents and #reagents > 0 and unpriced == 0) and mats or math.huge, source = r.scanned or 0,
    },
    tiebreak = r.name,
    items = { creates = createdID },
    children = (reagents and #reagents > 0) and ReagentRows(reagents) or nil,
    expandKey = RI.Key(prof, r.name),
    onEnter = function(frame)
      local function Extra(tt)
        W.DoubleLine(tt, "Merchant's Favor", r.cost and U.Favor(r.cost) or "?")
        local from = r.repSource == "vendor" and "" or (r.repSource == "guide" and "  (guide)" or "  (from the price)")
        W.DoubleLine(tt, "Needs", (r.rep or "Neutral") .. from .. (repOK and "  - you have it" or "  - not yet"))
        if r.skill then W.DoubleLine(tt, "Skill", tostring(r.skill)) end
        if createdID or createdName then
          W.DoubleLine(tt, "Makes", (createdName or U.ItemName(createdID) or "?") .. ((info and info.count and info.count > 1) and (" x" .. info.count) or ""))
        end
        if reagents and #reagents > 0 then
          tt:AddLine(" ")
          tt:AddLine("Reagents for one craft", 1, 0.82, 0)
          for _, g in ipairs(reagents) do
            local have = g.id and ns.Inventory:Count(g.id) or 0
            local c, e, t
            if g.id then c, e, t = ns.Pricing:Cost(g.id, g.n) end
            tt:AddDoubleLine(("  %s x%d  %s"):format(g.name or "?", g.n, U.Color(have >= g.n and U.COLOR.green or U.COLOR.gray, "(have " .. have .. ")")),
              c and ns.Pricing:Format(c, t, e) or U.Color(U.COLOR.dim, "not priced"), 1, 1, 1, 1, 1, 1)
          end
          if mats > 0 then
            tt:AddDoubleLine("Mats on the AH", U.Money(mats) .. (unpriced > 0 and U.Color(U.COLOR.gray, " + not priced") or ""), 1, 0.82, 0, 1, 1, 1)
          end
          tt:AddLine(("Details from: %s"):format(info and (info.src == "tradeskill" and "your profession window"
            or info.src == "schematic" and "the recipe's spell" or info.src == "builtin" and "the built-in scan" or "the recipe's tooltip") or "?"), 0.5, 0.5, 0.5)
        else
          tt:AddLine("Reagents aren't known yet: they're read from the recipe after login, at the vendor, or when you open the profession.", 0.6, 0.6, 0.6, true)
        end
        if r.itemID then
          local price, enough, t = ns.Pricing:Cost(r.itemID, 1)
          if price then W.DoubleLine(tt, "Recipe on the AH", ns.Pricing:Format(price, t, enough)) end
        end
        local fi = ns.Reputation:GetFactionInfo()
        if fi then tt:AddLine(("Sold by %s at %s."):format(fi.vendors[prof] or "?", fi.camp), 0.7, 0.7, 0.7, true) end
        if r.source == "guide" then
          tt:AddLine("From the guide: open the vendor once to load the exact list.", 0.6, 0.6, 0.6, true)
        end
        tt:AddLine("Click: reagents.  Shift-click: link / search the AH.", 0.5, 0.5, 0.5)
      end
      if r.itemID then
        W.TooltipItem(frame, r.itemID, Extra)
      else
        GameTooltip:SetOwner(frame, "ANCHOR_RIGHT")
        GameTooltip:SetText(r.fullName or r.name, 1, 1, 1)
        Extra(GameTooltip)
        GameTooltip:Show()
      end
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
  local sources, shown, withReagents = {}, 0, 0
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
        if row.children then withReagents = withReagents + 1 end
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
  self.summary:SetText(("Merchant's Favor: %s   |   Standing: %s   |   %d recipes shown, %d with reagents   |   Vendor lists: %s"):format(
    favor and U.Favor(favor) or "?", U.Color(U.COLOR.gold, d and d.standing or "Neutral"), shown, withReagents, table.concat(lists, ", ")))
end

ns.UI.RegisterTab(Tab)
