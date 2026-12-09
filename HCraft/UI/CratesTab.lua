-- Waylaid Crates tab: every crate type with its bundles, what you carry (yellow = partial,
-- green = full, blue check = sealed crate ready to hand in), rewards and AH cost.
local _, ns = ...
local L = ns.L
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

-- The crate's name after the "Waylaid Crate:" part, in the client's language once the item is known.
function V.ShortName(crate)
  if ns.isEnglish then return crate.short end
  local full = U.LocalItemName(ns.Items:GetID(crate.name), nil)
  return full and (full:match("^[^:]+:%s*(.+)$") or full) or crate.short
end

-- A bundle's item, in the client's language.
local function OptName(opt, itemID)
  return U.LocalItemName(itemID or ns.Items:GetID(opt.name), opt.name)
end

function V.Name(crate)
  local q = V.Quality(crate)
  return U.Color(U.QUALITY_COLOR[q] or U.COLOR.white, V.ShortName(crate))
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
    local text = ("%d %s"):format(opt.qty, OptName(opt, o.itemID))
    if o.have > 0 then text = text .. (" (%d)"):format(o.have) end
    if opt.unusable then -- players report the crate refuses it
      parts[#parts + 1] = U.IconText(o.itemID, 14) .. " " .. U.Color(U.COLOR.dim, text) .. U.ICON_CROSS
    else
      parts[#parts + 1] = U.IconText(o.itemID, 14) .. " " .. U.Color(OPTION_COLOR[o.state], text)
    end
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
  W.DoubleLine(tt, L["Rewards"], ("%d %s%s  +  %s"):format(crate.favor, ns.Reputation:FavorName(),
    crate.favorConfirmed and "" or U.Color(U.COLOR.gray, L[" (not confirmed)"]), U.Money(crate.silver)))
  if crate.favorSource == "yours" then
    tt:AddLine(L["  Favor: what your own turn-ins of this crate paid"], 0.6, 0.6, 0.6)
  elseif crate.favorSource == "similar" then
    tt:AddLine(L["  Favor: what your turn-ins of a crate like it paid"], 0.6, 0.6, 0.6)
  end
  if kind == "sealed" then
    tt:AddLine((L["Sealed and ready: hand it to %s, %s."]):format(info and info.crateNPC or L["the crate officer"],
      info and info.camp or L["your supply camp"]), 0.29, 0.64, 1, true)
    W.DoubleLine(tt, L["Sealed crates in bags"], tostring(status.sealed))
    return
  end
  local oldest
  for i in ipairs(crate.options) do
    local age = cost.options[i].age
    if age and (not oldest or age < oldest) then oldest = age end
  end
  tt:AddLine(" ")
  tt:AddLine(L["Fill with ONE bundle%s"]:format(oldest and L["  (AH %s)"]:format(U.Ago(oldest)) or ""), 1, 0.82, 0)
  for i, opt in ipairs(crate.options) do
    local o, c = status.options[i], cost.options[i]
    local left = "  " .. U.IconText(o.itemID, 14) .. " " .. U.Color(OPTION_COLOR[o.state], ("%d %s"):format(opt.qty, OptName(opt, o.itemID)))
    local right
    if opt.unusable then
      left = "  " .. U.IconText(o.itemID, 14) .. " " .. U.Color(U.COLOR.dim, ("%d %s"):format(opt.qty, OptName(opt, o.itemID)))
      right = U.Color(U.COLOR.red, L["the crate refuses it"])
    elseif o.state == "full" then
      right = U.Color(U.COLOR.green, (L["%d/%d  ready"]):format(math.min(o.have, o.need), o.need))
    else
      local missingQty = o.need - o.have
      local price
      if c.missing then
        price = P:Format(c.missing, c.age, c.enough) .. U.Color(U.COLOR.gray, (L["  (%s each)"]):format(U.Money(c.missing / missingQty)))
      else
        price = P:Format(nil, c.age)
      end
      right = ("%d/%d  %s"):format(o.have, o.need, price)
    end
    tt:AddDoubleLine(left, right, 1, 1, 1, 1, 1, 1)
  end
  for _, opt in ipairs(crate.options) do
    if opt.unusable then
      tt:AddLine(L["Players report that this crate won't take that bundle, so HCraft never suggests it."], 1, 0.5, 0.5, true)
      break
    end
  end
  local carried = status.unfilled > 0
  if status.state == "full" then
    tt:AddLine(L["You have a full bundle: put it in the crate to seal it."], 0.25, 1, 0.25, true)
  elseif cost.cheapestMissingIndex then
    local i = cost.cheapestMissingIndex
    local total, note = cost.cheapestMissing, ""
    if not carried then
      if cost.cratePrice then total, note = total + cost.cratePrice, L[" incl. the crate"] else note = L[" + a crate"] end
    end
    W.DoubleLine(tt, L["Cheapest to finish"], ("%s: %s%s"):format(OptName(crate.options[i]), U.Money(total), note))
    W.DoubleLine(tt, L["Per Favor"], U.Money(total / crate.favor))
  elseif not oldest then
    tt:AddLine(L["Auction house: no prices yet. Open the AH and press Full scan."], 0.6, 0.6, 0.6, true)
  end
  if not carried and cost.cratePrice then W.DoubleLine(tt, L["Crate on the AH"], P:Format(cost.cratePrice, P:Get(cost.crateID).t)) end
  if info then tt:AddLine((L["Sealed crates go to %s, %s."]):format(info.crateNPC, info.camp), 0.6, 0.6, 0.6, true) end
  local S = ns.Data.SUPPLY
  tt:AddLine(L["Or put a %s on it (%s at %s): +%d rep instead of Favor."]:format(U.LocalItemName(S.receipt, "Forged Delivery Receipt"),
    U.Favor(S.receiptFavor), U.StandingLabel("Friendly"), ns.Writs:ReceiptRep()), 0.6, 0.8, 1, true)
end

-- The Forged Delivery Receipt: how it works and what its reputation costs now. Shared by the
-- receipt's own tooltip and the Craftsman tab's receipt row.
function V.AddReceiptDetails(tt)
  local S, info = ns.Data.SUPPLY, ns.Reputation:GetFactionInfo()
  local rep = ns.Writs:ReceiptRep()
  tt:AddLine(L["Sold by %s at your camp for %s (%s). Use it on any empty Waylaid Crate and hand the container to %s: +%d rep, no daily limit."]:format(
    info and info.scribe or "?", U.Favor(S.receiptFavor), U.StandingLabel("Friendly"), info and info.crateNPC or "?", rep), 1, 1, 1, true)
  local crateID, price, t = ns.Crates:CheapestCrate()
  if price then
    W.DoubleLine(tt, L["Cheapest crate on the AH"], U.IconText(crateID, 14) .. " " .. ns.Pricing:Format(price, t))
    if price > 0 then W.DoubleLine(tt, L["Rep per gold"], ("%.1f"):format(rep / (price / 10000))) end
  else
    tt:AddLine(L["Auction house: no prices yet. Open the AH and press Full scan."], 0.6, 0.6, 0.6, true)
  end
  local held, ready = ns.Inventory:BagCount(S.receipt), ns.Inventory:BagCount(S.container)
  if held > 0 or ready > 0 then W.DoubleLine(tt, L["In bags"], L["%d receipts, %d containers"]:format(held, ready)) end
end

function V.Tooltip(owner, crate)
  local status = ns.Crates:Status(crate)
  local id = ns.Items:GetID(crate.name)
  local function Extra(tt)
    if not id then tt:AddLine(crate.name, 1, 0.82, 0) end
    tt:AddLine(L["%s crate, level %d. Fill it with ONE complete bundle."]:format(L[ns.Data.CRATE_TIERS[crate.tier]], crate.level), 1, 1, 1, true)
    W.DoubleLine(tt, L["In bags"], (L["%d to fill, %d sealed"]):format(status.unfilled, status.sealed))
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
  local crate, kind = ns.Crates:FromItem(itemID, U.ItemName(itemID))
  if kind == "unread" then
    tt:AddLine(" ")
    tt:AddLine(ns.title, 1, 0.82, 0)
    tt:AddLine(L["Read the label (right-click) to see which supplies this crate wants."], 0.8, 0.8, 0.8, true)
    return
  end
  if not crate then return end
  tt:AddLine(" ")
  tt:AddLine(ns.title .. U.Color(U.COLOR.gray, L["  %s crate, level %d"]:format(L[ns.Data.CRATE_TIERS[crate.tier] or ""], crate.level)), 1, 0.82, 0)
  V.AddDetails(tt, crate, kind)
end)

-- Supply-camp items' own tooltips: receipts, containers, quills and Shipping Labels.
W.OnItemTooltip(function(tt, itemID)
  local S = ns.Data.SUPPLY
  if itemID ~= S.receipt and itemID ~= S.container and itemID ~= S.quill and itemID ~= S.labels[1] and itemID ~= S.labels[2] then
    return
  end
  local info = ns.Reputation and ns.Reputation:GetFactionInfo()
  local npc, camp = info and info.crateNPC or L["the crate officer"], info and info.camp or L["your supply camp"]
  tt:AddLine(" ")
  tt:AddLine(ns.title, 1, 0.82, 0)
  if itemID == S.receipt then
    V.AddReceiptDetails(tt)
  elseif itemID == S.container then
    tt:AddLine(L["Hand it to %s, %s: +%d rep."]:format(npc, camp, ns.Writs:ReceiptRep()), 0.8, 0.8, 0.8, true)
  elseif itemID == S.quill then
    tt:AddLine(L["Rewrites a Craftsman's Writ into another random order of the same tier: a use for a writ you've already done, since each order counts once per character."], 0.8, 0.8, 0.8, true)
  else
    tt:AddLine(L["Hand it to %s, %s: +%s rep and %s, once per character."]:format(npc, camp, U.Commas(S.labelRep), U.Favor(S.labelFavor)), 0.8, 0.8, 0.8, true)
    tt:AddLine(L["Then %s gives two more one-time quests: 3 more crates for +%s rep, then 3 writs for +%s rep."]:format(npc,
      U.Commas(S.hiredRep), U.Commas(S.specialRep)), 0.6, 0.8, 1, true)
  end
end)

function V.TierOptions()
  local items = { { value = "all", text = L["Tier: All"] } }
  for i, name in ipairs(ns.Data.CRATE_TIERS) do items[#items + 1] = { value = i, text = L[name] } end
  return items
end

function V.GoodsOptions()
  local items = { { value = "all", text = L["Goods: All"] } }
  for _, g in ipairs({ "Herbs", "Ore", "Ingots", "Textiles", "Fabrics", "Parts", "Curiosities" }) do
    items[#items + 1] = { value = g, text = L[g] }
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
    local parts = { U.Color(U.COLOR.gold, L["%s (level %d)"]:format(L[ns.Data.CRATE_TIERS[g.tier]], level)),
                    U.Color(U.COLOR.white, L["%d crates"]:format(g.count)) }
    local costText
    if g.cost and g.cost > 0 then
      costText = U.Money(g.cost) .. (g.unpriced and U.Color(U.COLOR.gray, " +?") or "")
    elseif g.unpriced then
      costText = U.Color(U.COLOR.gray, L["cost ?"])
    else
      costText = U.Color(U.COLOR.green, L["nothing to buy"])
    end
    parts[#parts + 1] = U.Color(U.COLOR.green, "+") .. U.Favor(g.favor or 0) .. "  " .. costText
    if g.sealed > 0 then parts[#parts + 1] = U.Color(U.COLOR.blue, L["%d sealed, ready to hand in"]:format(g.sealed)) end
    g.title = table.concat(parts, U.Color(U.COLOR.dim, "  -  "))
  end
  return groups
end

function V.FilterBar(parent, state, onChange)
  local bar = CreateFrame("Frame", nil, parent)
  bar:SetHeight(24)
  local tier = W.Dropdown(bar, 140, V.TierOptions, function(v) state.tier = v ~= "all" and v or nil; onChange() end)
  tier:SetPoint("LEFT", 0, 0)
  tier:SetValue(state.tier or "all", state.tier and L[ns.Data.CRATE_TIERS[state.tier]] or L["Tier: All"])
  local goods = W.Dropdown(bar, 140, V.GoodsOptions, function(v) state.goods = v ~= "all" and v or nil; onChange() end)
  goods:SetPoint("LEFT", tier, "RIGHT", 4, 0)
  goods:SetValue(state.goods or "all", state.goods and L[state.goods] or L["Goods: All"])
  local carried = W.Check(bar, L["Only crates I carry"], function(v) state.carried = v; onChange() end)
  carried:SetPoint("LEFT", goods, "RIGHT", 10, 0)
  carried:SetChecked(state.carried and true or false)
  local fillable = W.Check(bar, L["Only bundles I can fill"], function(v) state.fillable = v; onChange() end)
  fillable:SetPoint("LEFT", carried, "RIGHT", carried.label:GetStringWidth() + 14, 0)
  fillable:SetChecked(state.fillable and true or false)
  return bar
end

---------------------------------------------------------------------------
-- The tab
---------------------------------------------------------------------------
local Tab = { id = "crates", title = L["Waylaid Crates"] }

local COLUMNS = {
  { key = "status", title = "", width = 34, align = "CENTER", tooltip = L["Blue check + number: sealed crates in your bags, ready to hand in. Green: you have a full bundle. Yellow: part of a bundle."] },
  { key = "name", title = L["Crate"], width = 190 },
  { key = "level", title = L["Lvl"], width = 32, align = "CENTER", number = true },
  { key = "favor", title = L["Favor"], width = 58, align = "RIGHT", number = true, tooltip = L["Merchant's Favor per sealed crate. Grey: not confirmed yet (Artisan)."] },
  { key = "silver", title = L["Coin"], width = 70, align = "RIGHT", money = true },
  { key = "carried", title = L["Bags"], width = 40, align = "CENTER", number = true, tooltip = L["Unfilled crates of this type in your bags."] },
  { key = "bundles", title = L["Bundles (fill with one)"], width = 0 },
  { key = "cost", title = L["AH cost"], width = 100, align = "RIGHT", money = true, tooltip = L["Cheapest way to finish a bundle on the AH, counting what you already have. Grey = old prices."] },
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
  self.table = W.Table(parent, COLUMNS, { name = "crates", sortKey = "level", collapsed = self.collapsed, emptyText = L["No crates match these filters."] })
  self.table:SetPoint("TOPLEFT", filters, "BOTTOMLEFT", 0, -24)
  self.table:SetPoint("BOTTOMRIGHT", 0, 0)
end

local function Row(crate, st)
  local cost = ns.Crates:Cost(crate, st)
  local status, statusSort = V.Status(st)
  local costText, costCell = U.Color(U.COLOR.dim, L["scan the AH"]), nil
  if st.state == "full" or st.state == "sealed" then
    costText = U.Color(U.COLOR.green, L["have it"])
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
    L["Sealed, ready to hand in: %s (%s)"]:format(U.Color(U.COLOR.blue, s.sealed), U.Color(U.COLOR.white, L["+%d Favor"]:format(s.sealedFavor))),
    (L["To fill: %s"]):format(U.Color(U.COLOR.white, s.unfilled)),
    (L["Fillable now: %s"]):format(U.Color(U.COLOR.green, s.fillable)),
  }
  if s.unread > 0 then
    parts[#parts + 1] = U.Color(U.COLOR.yellow, (s.unread == 1 and L["%d unread Waylaid Crate: right-click to read the label"] or L["%d unread Waylaid Crates: right-click to read the label"]):format(s.unread))
  end
  self.summary:SetText(table.concat(parts, "   |   "))
end

ns.UI.RegisterTab(Tab)
