-- Recipes tab: Merchant's Favor recipes per profession, grouped by the reputation they need.
local _, ns = ...
local U, W = ns.U, ns.UI.W

local Tab = { id = "recipes", title = "Recipes" }

local GATES = { "Neutral", "Friendly", "Honored", "Revered", "Exalted" }
local GATE_ORDER = {}
for i, g in ipairs(GATES) do GATE_ORDER[g] = i end

local COLUMNS = {
  { key = "status", title = "", width = 26, align = "CENTER", tooltip = "Check: you know it. Coin: you can buy it now (reputation and Favor). Lock: reputation too low." },
  { key = "name", title = "Recipe", width = 280 },
  { key = "prof", title = "Profession", width = 110 },
  { key = "skill", title = "Skill", width = 46, align = "CENTER" },
  { key = "level", title = "Lvl", width = 38, align = "CENTER", tooltip = "Required character level of the crafted item (from the guide)." },
  { key = "cost", title = "Favor", width = 56, align = "RIGHT" },
  { key = "rep", title = "Needs", width = 80, align = "CENTER" },
  { key = "source", title = "", width = 0, tooltip = "Where this list comes from: the vendor scan (exact) or the guide (until you open the vendor)." },
}

local function ProfOptions()
  local items = { { value = "all", text = "Profession: All" } }
  for _, p in ipairs(ns.Data.PROFESSIONS) do items[#items + 1] = { value = p, text = p } end
  return items
end

function Tab:Create(parent)
  self.state = ns.db.window.recipesFilter or {}
  ns.db.window.recipesFilter = self.state
  local bar = CreateFrame("Frame", nil, parent)
  bar:SetHeight(24)
  bar:SetPoint("TOPLEFT", 0, 0)
  bar:SetPoint("TOPRIGHT", 0, 0)
  local prof = W.Dropdown(bar, 170, ProfOptions, function(v) self.state.prof = v ~= "all" and v or nil; self:Refresh() end)
  prof:SetPoint("LEFT", 0, 0)
  prof:SetValue(self.state.prof or "all", self.state.prof or "Profession: All")
  local buyable = W.Check(bar, "Only what I can buy now", function(v) self.state.buyable = v; self:Refresh() end)
  buyable:SetPoint("LEFT", prof, "RIGHT", 10, 0)
  buyable:SetChecked(self.state.buyable and true or false)
  local hideKnown = W.Check(bar, "Hide known", function(v) self.state.hideKnown = v; self:Refresh() end)
  hideKnown:SetPoint("LEFT", buyable, "RIGHT", buyable.label:GetStringWidth() + 14, 0)
  hideKnown:SetChecked(self.state.hideKnown and true or false)
  local search = W.SearchBox(bar, 140, function(text) self.state.search = text; self:Refresh() end)
  search:SetPoint("LEFT", hideKnown, "RIGHT", hideKnown.label:GetStringWidth() + 14, 0)
  search:SetText(self.state.search or "")

  self.summary = W.Text(parent, "GameFontHighlightSmall")
  self.summary:SetPoint("TOPLEFT", bar, "BOTTOMLEFT", 2, -6)
  self.summary:SetPoint("TOPRIGHT", bar, "BOTTOMRIGHT", 0, -6)
  self.collapsed = ns.db.window.recipesCollapsed or {}
  ns.db.window.recipesCollapsed = self.collapsed
  self.table = W.Table(parent, COLUMNS, { name = "recipes", sortKey = "skill", collapsed = self.collapsed, emptyText = "No recipes match these filters." })
  self.table:SetPoint("TOPLEFT", bar, "BOTTOMLEFT", 0, -24)
  self.table:SetPoint("BOTTOMRIGHT", 0, 0)
end

local function Row(r, prof, favor)
  local known = r.known or (r.itemID and ns.Vendor:IsRecipeKnown(r.itemID))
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
  local repColor = repOK and U.COLOR.green or U.COLOR.red
  local source = r.source == "vendor" and U.Color(U.COLOR.gray, "vendor scan " .. U.Ago(r.scanned))
    or U.Color(U.COLOR.dim, "guide")
  return {
    recipe = r, known = known, affordable = affordable,
    icon = r.itemID and U.ItemIcon(r.itemID) or 134939,
    cells = {
      status = status,
      name = U.Color(known and U.COLOR.gray or U.COLOR.white, r.fullName or r.name),
      prof = prof,
      skill = r.skill and tostring(r.skill) or "",
      level = r.level and tostring(r.level) or "",
      cost = r.cost and tostring(r.cost) or "?",
      rep = U.Color(repColor, r.rep or "Neutral"),
      source = source,
    },
    sort = {
      status = sortStatus, name = r.name, prof = prof, skill = r.skill or 0, level = r.level or 0,
      cost = r.cost or 0, rep = GATE_ORDER[r.rep or "Neutral"] or 1,
    },
    tiebreak = r.name,
    onEnter = function(frame)
      local function Extra(tt)
        W.DoubleLine(tt, "Merchant's Favor", r.cost and tostring(r.cost) or "?")
        W.DoubleLine(tt, "Needs", (r.rep or "Neutral") .. (repOK and "  (you have it)" or "  (not yet)"))
        if r.skill then W.DoubleLine(tt, "Skill", tostring(r.skill)) end
        local info = ns.Reputation:GetFactionInfo()
        if info then
          tt:AddLine(("Sold by %s at %s."):format(info.vendors[prof] or "?", info.camp), 0.7, 0.7, 0.7, true)
        end
        if r.source ~= "vendor" then
          tt:AddLine("From the guide: open the vendor once to load the exact list.", 0.6, 0.6, 0.6, true)
        end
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
    onClick = function()
      if IsShiftKeyDown() and r.itemID then W.LinkInChat(r.itemID) end
    end,
  }
end

function Tab:Refresh()
  if not self.table then return end
  local st = self.state
  local favor = ns.Reputation:GetFavor()
  local search = st.search and st.search ~= "" and st.search:lower() or nil
  local groups, byKey = {}, {}
  local scannedProfs, shown = 0, 0
  local profs = st.prof and { st.prof } or ns.Data.PROFESSIONS
  for _, prof in ipairs(profs) do
    local recipes, scan = ns.Vendor:GetRecipes(prof)
    if scan then scannedProfs = scannedProfs + 1 end
    for _, r in ipairs(recipes) do
      local row = Row(r, prof, favor)
      local keep = true
      if st.hideKnown and row.known then keep = false end
      if keep and st.buyable and not row.affordable then keep = false end
      if keep and search and not (r.name or ""):lower():find(search, 1, true) then keep = false end
      if keep then
        local gate = r.rep or "Neutral"
        local key = (st.prof and "" or (prof .. ":")) .. gate
        local g = byKey[key]
        if not g then
          local title = st.prof and gate or (prof .. "  -  " .. gate)
          g = { key = "recipes:" .. key, title = title, rows = {}, order = (st.prof and 0 or (#groups + 1) * 10), gate = GATE_ORDER[gate] or 9, prof = prof }
          byKey[key] = g
          groups[#groups + 1] = g
        end
        g.rows[#g.rows + 1] = row
        shown = shown + 1
      end
    end
  end
  table.sort(groups, function(a, b)
    if a.prof ~= b.prof then
      local ia, ib = 0, 0
      for i, p in ipairs(ns.Data.PROFESSIONS) do
        if p == a.prof then ia = i end
        if p == b.prof then ib = i end
      end
      return ia < ib
    end
    return a.gate < b.gate
  end)
  for _, g in ipairs(groups) do
    local gateName = GATES[g.gate] or "?"
    local ok = ns.Reputation:MeetsStanding(gateName)
    g.title = U.Color(U.COLOR.gold, g.title) .. U.Color(U.COLOR.dim, "  -  ") .. U.Color(U.COLOR.white, #g.rows .. " recipes")
      .. U.Color(U.COLOR.dim, "  -  ") .. (ok and U.Color(U.COLOR.green, "unlocked") or U.Color(U.COLOR.red, "needs " .. gateName))
  end
  self.table:SetGroups(groups)
  local d = ns.Reputation:Get()
  self.summary:SetText(("Merchant's Favor: %s   |   Standing: %s   |   %d recipes shown   |   Vendor lists scanned: %d of %d (open each vendor once to load exact prices and gates)")
    :format(U.Color(U.COLOR.white, favor and U.Commas(favor) or "?"), U.Color(U.COLOR.gold, d and d.standing or "Neutral"),
      shown, scannedProfs, #profs))
end

ns.UI.RegisterTab(Tab)
