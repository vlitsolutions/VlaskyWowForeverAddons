-- Waylaid Crates tab: every crate type with its bundles, what you carry (yellow = partial,
-- green = full, blue check = sealed crate ready to hand in), rewards and AH cost.
local _, ns = ...
local U, W = ns.U, ns.UI.W

local V = {}
ns.UI.CrateView = V

local CRATE_ICON = 236994

function V.Icon(crate)
  local id = ns.Items:GetID(crate.name)
  return id and U.ItemIcon(id) or CRATE_ICON
end

-- Item quality of the crate (white / green ...). Until the crate's item ID is known, crafted-goods
-- crates count as green and gathered-goods crates as white (crafted ones pay more Favor).
function V.Quality(crate)
  local id = ns.Items:GetID(crate.name)
  local q = id and U.ItemQuality(id)
  if q then return q, true end
  return crate.kind == "crafted" and 2 or 1, false
end

function V.Name(crate)
  local q = V.Quality(crate)
  return U.Color(U.QUALITY_COLOR[q] or U.COLOR.white, crate.short)
end

-- Sorts by quality (best first), then Favor, then name.
function V.NameSort(crate)
  return ("%d-%03d-%s"):format(9 - V.Quality(crate), 999 - (crate.favor or 0), crate.short)
end

function V.Status(status)
  if status.sealed > 0 then
    return U.ICON_CHECK .. U.Color(U.COLOR.blue, status.sealed), 4
  elseif status.state == "full" then
    return U.Color(U.COLOR.green, "*"), 3
  elseif status.state == "partial" then
    return U.Color(U.COLOR.yellow, "*"), 2
  end
  return "", 1
end

-- "45 [Favor icon]"; grey when the amount isn't confirmed yet (Artisan crates). No trailing "?",
-- so the numbers and icons stay lined up.
function V.Favor(crate)
  if crate.favorConfirmed then return U.Favor(crate.favor) end
  return U.Color(U.COLOR.gray, U.Commas(crate.favor)) .. " " .. U.FavorIcon()
end

local OPTION_COLOR = { full = U.COLOR.green, partial = U.COLOR.yellow, none = U.COLOR.gray }

-- "20 Peacebloom 12" - each bundle coloured by how much of it you have
function V.Bundles(crate, status)
  local parts = {}
  for i, opt in ipairs(crate.options) do
    local o = status.options[i]
    local text = ("%d %s"):format(opt.qty, opt.name)
    if o.have > 0 then text = text .. (" (%d)"):format(o.have) end
    parts[#parts + 1] = U.IconText(o.itemID, 14) .. " " .. U.Color(OPTION_COLOR[o.state], text)
  end
  return table.concat(parts, U.Color(U.COLOR.dim, " | "))
end

-- Rewards, each bundle (have / need, AH cost of the missing part and price each) and the
-- cheapest way to finish. Shared by the table row tooltip and the crate item's own tooltip.
-- kind: "crate" (unfilled) or "sealed".
function V.AddDetails(tt, crate, kind)
  local P = ns.Pricing
  local status = ns.Crates:Status(crate)
  local cost = ns.Crates:Cost(crate, status)
  local info = ns.Reputation:GetFactionInfo()
  W.DoubleLine(tt, "Rewards", ("%d Merchant's Favor%s  +  %s"):format(crate.favor,
    crate.favorConfirmed and "" or U.Color(U.COLOR.gray, " (not confirmed)"), U.Money(crate.silver)))
  if kind == "sealed" then
    tt:AddLine(("Sealed and ready: hand it to %s, %s."):format(info and info.crateNPC or "the crate officer",
      info and info.camp or "your supply camp"), 0.29, 0.64, 1, true)
    W.DoubleLine(tt, "Sealed crates in bags", tostring(status.sealed))
    return
  end
  local oldest
  for i in ipairs(crate.options) do
    local age = cost.options[i].age
    if age and (not oldest or age < oldest) then oldest = age end
  end
  tt:AddLine(" ")
  tt:AddLine(("Fill with ONE bundle%s"):format(oldest and ("  (AH " .. U.Ago(oldest) .. ")") or ""), 1, 0.82, 0)
  for i, opt in ipairs(crate.options) do
    local o, c = status.options[i], cost.options[i]
    local left = "  " .. U.IconText(o.itemID, 14) .. " " .. U.Color(OPTION_COLOR[o.state], ("%d %s"):format(opt.qty, opt.name))
    local right
    if o.state == "full" then
      right = U.Color(U.COLOR.green, ("%d/%d  ready"):format(math.min(o.have, o.need), o.need))
    else
      local missingQty = o.need - o.have
      local price
      if c.missing then
        price = P:Format(c.missing, c.age, c.enough) .. U.Color(U.COLOR.gray, ("  (%s each)"):format(U.Money(c.missing / missingQty)))
      else
        price = P:Format(nil, c.age)
      end
      right = ("%d/%d  %s"):format(o.have, o.need, price)
    end
    tt:AddDoubleLine(left, right, 1, 1, 1, 1, 1, 1)
  end
  local carried = status.unfilled > 0
  if status.state == "full" then
    tt:AddLine("You have a full bundle: put it in the crate to seal it.", 0.25, 1, 0.25, true)
  elseif cost.cheapestMissingIndex then
    local i = cost.cheapestMissingIndex
    local total, note = cost.cheapestMissing, ""
    if not carried then
      if cost.cratePrice then total, note = total + cost.cratePrice, " incl. the crate" else note = " + a crate" end
    end
    W.DoubleLine(tt, "Cheapest to finish", ("%s: %s%s"):format(crate.options[i].name, U.Money(total), note))
    W.DoubleLine(tt, "Per Favor", U.Money(total / crate.favor))
  elseif not oldest then
    tt:AddLine("Auction house: no prices yet. Open the AH and press Full scan.", 0.6, 0.6, 0.6, true)
  end
  if not carried and cost.cratePrice then W.DoubleLine(tt, "Crate on the AH", P:Format(cost.cratePrice, P:Get(cost.crateID).t)) end
  if info then tt:AddLine(("Sealed crates go to %s, %s."):format(info.crateNPC, info.camp), 0.6, 0.6, 0.6, true) end
end

function V.Tooltip(owner, crate)
  local status = ns.Crates:Status(crate)
  local id = ns.Items:GetID(crate.name)
  local function Extra(tt)
    if not id then tt:AddLine(crate.name, 1, 0.82, 0) end
    tt:AddLine(("%s crate, level %d. Fill it with ONE complete bundle."):format(ns.Data.CRATE_TIERS[crate.tier], crate.level), 1, 1, 1, true)
    W.DoubleLine(tt, "In bags", ("%d to fill, %d sealed"):format(status.unfilled, status.sealed))
    V.AddDetails(tt, crate, "crate")
  end
  if id then
    W.TooltipItem(owner, id, Extra)
  else
    GameTooltip:SetOwner(owner, "ANCHOR_RIGHT")
    Extra(GameTooltip)
    GameTooltip:Show()
  end
end

-- The crate item's own tooltip (unfilled, sealed or not yet read), wherever it's shown.
W.OnItemTooltip(function(tt, itemID)
  if not ns.Crates then return end
  local crate, kind = ns.Crates:FromItemName(U.ItemName(itemID))
  if kind == "unread" then
    tt:AddLine(" ")
    tt:AddLine(ns.title, 1, 0.82, 0)
    tt:AddLine("Read the label (right-click) to see which supplies this crate wants.", 0.8, 0.8, 0.8, true)
    return
  end
  if not crate then return end
  tt:AddLine(" ")
  tt:AddLine(ns.title .. U.Color(U.COLOR.gray, ("  %s crate, level %d"):format(ns.Data.CRATE_TIERS[crate.tier] or "", crate.level)), 1, 0.82, 0)
  V.AddDetails(tt, crate, kind)
end)

function V.TierOptions()
  local items = { { value = "all", text = "Tier: All" } }
  for i, name in ipairs(ns.Data.CRATE_TIERS) do items[#items + 1] = { value = i, text = name } end
  return items
end

function V.GoodsOptions()
  local items = { { value = "all", text = "Goods: All" } }
  for _, g in ipairs({ "Herbs", "Ore", "Ingots", "Textiles", "Fabrics", "Parts", "Curiosities" }) do
    items[#items + 1] = { value = g, text = g }
  end
  return items
end

function V.Filter(state)
  local out = {}
  for _, crate in ipairs(ns.Crates:All()) do
    local ok = true
    if state.tier and crate.tier ~= state.tier then ok = false end
    if ok and state.goods and crate.group ~= state.goods then ok = false end
    if ok and (state.carried or state.fillable) then
      local st = ns.Crates:Status(crate)
      if state.carried and st.unfilled + st.sealed == 0 then ok = false end
      if ok and state.fillable and st.bestRatio < 1 then ok = false end
    end
    if ok then out[#out + 1] = crate end
  end
  return out
end

-- Groups by tier with a header like "Journeyman (level 10) - 7 crates - 2 sealed"
function V.Groups(crates, makeRow)
  local groups, byTier = {}, {}
  for _, crate in ipairs(crates) do
    local g = byTier[crate.tier]
    if not g then
      g = { key = "tier:" .. crate.tier, tier = crate.tier, rows = {}, sealed = 0, count = 0 }
      byTier[crate.tier] = g
      groups[#groups + 1] = g
    end
    local st = ns.Crates:Status(crate)
    g.sealed = g.sealed + st.sealed
    g.count = g.count + 1
    g.favor = (g.favor or 0) + crate.favor
    -- what filling every crate in the group would cost (cheapest bundle, plus the crate if not carried)
    if st.state ~= "full" and st.state ~= "sealed" then
      local cost = ns.Crates:Cost(crate, st)
      if cost.cheapestMissing then
        local total = cost.cheapestMissing
        if st.unfilled == 0 then
          if cost.cratePrice then total = total + cost.cratePrice else g.unpriced = true end
        end
        g.cost = (g.cost or 0) + total
      else
        g.unpriced = true
      end
    end
    g.rows[#g.rows + 1] = makeRow(crate, st)
  end
  table.sort(groups, function(a, b) return a.tier < b.tier end)
  for _, g in ipairs(groups) do
    local level = ({ 10, 10, 20, 35 })[g.tier]
    local parts = { U.Color(U.COLOR.gold, ns.Data.CRATE_TIERS[g.tier] .. " (level " .. level .. ")"),
                    U.Color(U.COLOR.white, g.count .. " crates") }
    local costText
    if g.cost and g.cost > 0 then
      costText = U.Money(g.cost) .. (g.unpriced and U.Color(U.COLOR.gray, " +?") or "")
    elseif g.unpriced then
      costText = U.Color(U.COLOR.gray, "cost ?")
    else
      costText = U.Color(U.COLOR.green, "nothing to buy")
    end
    parts[#parts + 1] = U.Color(U.COLOR.green, "+") .. U.Favor(g.favor or 0) .. "  " .. costText
    if g.sealed > 0 then parts[#parts + 1] = U.Color(U.COLOR.blue, g.sealed .. " sealed, ready to hand in") end
    g.title = table.concat(parts, U.Color(U.COLOR.dim, "  -  "))
  end
  return groups
end

function V.FilterBar(parent, state, onChange)
  local bar = CreateFrame("Frame", nil, parent)
  bar:SetHeight(24)
  local tier = W.Dropdown(bar, 140, V.TierOptions, function(v) state.tier = v ~= "all" and v or nil; onChange() end)
  tier:SetPoint("LEFT", 0, 0)
  tier:SetValue(state.tier or "all", state.tier and ns.Data.CRATE_TIERS[state.tier] or "Tier: All")
  local goods = W.Dropdown(bar, 140, V.GoodsOptions, function(v) state.goods = v ~= "all" and v or nil; onChange() end)
  goods:SetPoint("LEFT", tier, "RIGHT", 4, 0)
  goods:SetValue(state.goods or "all", state.goods or "Goods: All")
  local carried = W.Check(bar, "Only crates I carry", function(v) state.carried = v; onChange() end)
  carried:SetPoint("LEFT", goods, "RIGHT", 10, 0)
  carried:SetChecked(state.carried and true or false)
  local fillable = W.Check(bar, "Only bundles I can fill", function(v) state.fillable = v; onChange() end)
  fillable:SetPoint("LEFT", carried, "RIGHT", carried.label:GetStringWidth() + 14, 0)
  fillable:SetChecked(state.fillable and true or false)
  return bar
end

---------------------------------------------------------------------------
-- The tab
---------------------------------------------------------------------------
local Tab = { id = "crates", title = "Waylaid Crates" }

local COLUMNS = {
  { key = "status", title = "", width = 34, align = "CENTER", tooltip = "Blue check + number: sealed crates in your bags, ready to hand in. Green: you have a full bundle. Yellow: part of a bundle." },
  { key = "name", title = "Crate", width = 190 },
  { key = "level", title = "Lvl", width = 32, align = "CENTER", number = true },
  { key = "favor", title = "Favor", width = 58, align = "RIGHT", number = true, tooltip = "Merchant's Favor per sealed crate. Grey: not confirmed yet (Artisan)." },
  { key = "silver", title = "Coin", width = 70, align = "RIGHT", money = true },
  { key = "carried", title = "Bags", width = 40, align = "CENTER", number = true, tooltip = "Unfilled crates of this type in your bags." },
  { key = "bundles", title = "Bundles (fill with one)", width = 0 },
  { key = "cost", title = "AH cost", width = 100, align = "RIGHT", money = true, tooltip = "Cheapest way to finish a bundle on the AH, counting what you already have. Grey = old prices." },
}

function Tab:Create(parent)
  self.state = ns.db.window.cratesFilter or {}
  ns.db.window.cratesFilter = self.state
  local filters = V.FilterBar(parent, self.state, function() self:Refresh() end)
  filters:SetPoint("TOPLEFT", 0, 0)
  filters:SetPoint("TOPRIGHT", 0, 0)
  self.summary = W.Text(parent, "GameFontHighlightSmall")
  self.summary:SetPoint("TOPLEFT", filters, "BOTTOMLEFT", 2, -6)
  self.summary:SetPoint("TOPRIGHT", filters, "BOTTOMRIGHT", 0, -6)
  self.collapsed = ns.db.window.cratesCollapsed or {}
  ns.db.window.cratesCollapsed = self.collapsed
  self.table = W.Table(parent, COLUMNS, { name = "crates", sortKey = "level", collapsed = self.collapsed, emptyText = "No crates match these filters." })
  self.table:SetPoint("TOPLEFT", filters, "BOTTOMLEFT", 0, -24)
  self.table:SetPoint("BOTTOMRIGHT", 0, 0)
end

local function Row(crate, st)
  local cost = ns.Crates:Cost(crate, st)
  local status, statusSort = V.Status(st)
  local costText, costCell = U.Color(U.COLOR.dim, "scan the AH"), nil
  if st.state == "full" or st.state == "sealed" then
    costText = U.Color(U.COLOR.green, "have it")
  elseif cost.cheapestMissing then
    local i = cost.cheapestMissingIndex
    costText, costCell = "", ns.Pricing:Cell(cost.cheapestMissing, cost.options[i].age, cost.options[i].enough)
  end
  return {
    icon = V.Icon(crate),
    money = { silver = { crate.silver }, cost = costCell },
    cells = {
      status = status, name = V.Name(crate), level = tostring(crate.level), favor = V.Favor(crate),
      silver = "", carried = st.unfilled > 0 and ("x" .. st.unfilled) or "",
      bundles = V.Bundles(crate, st), cost = costText,
    },
    sort = {
      status = statusSort, name = V.NameSort(crate), level = crate.level * 10 + crate.tier, favor = crate.favor,
      silver = crate.silver, carried = st.unfilled, bundles = st.bestRatio,
      cost = (st.state == "full" or st.state == "sealed") and 0 or (cost.cheapestMissing or math.huge),
    },
    tiebreak = crate.short,
    items = { name = ns.Items:GetID(crate.name) },
    onEnter = function(frame) V.Tooltip(frame, crate) end,
    onLeave = function() GameTooltip:Hide() end,
    onClick = function(_, _, _, itemID)
      local id = itemID or ns.Items:GetID(crate.name)
      if IsShiftKeyDown() and id then W.ShiftClickItem(id) end
    end,
  }
end

function Tab:Refresh()
  if not self.table then return end
  local crates = V.Filter(self.state)
  self.table:SetGroups(V.Groups(crates, Row))
  local s = ns.Crates:Summary()
  local parts = {
    ("Sealed, ready to hand in: %s (%s)"):format(U.Color(U.COLOR.blue, s.sealed), U.Color(U.COLOR.white, "+" .. s.sealedFavor .. " Favor")),
    ("To fill: %s"):format(U.Color(U.COLOR.white, s.unfilled)),
    ("Fillable now: %s"):format(U.Color(U.COLOR.green, s.fillable)),
  }
  if s.unread > 0 then
    parts[#parts + 1] = U.Color(U.COLOR.yellow, ("%d unread Waylaid Crate%s: right-click to read the label"):format(s.unread, s.unread == 1 and "" or "s"))
  end
  self.summary:SetText(table.concat(parts, "   |   "))
end

ns.UI.RegisterTab(Tab)
