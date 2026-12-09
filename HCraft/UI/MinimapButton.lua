-- Minimap button and addon-compartment entry. Hover for a summary, click to open the window.
local _, ns = ...
local L = ns.L
local U, W = ns.U, ns.UI.W

local MB = {}
ns.UI.MinimapButton = MB

local button
local CRATE_ITEM = 248549 -- Waylaid Crate: its icon is the button's picture
local CRATE_ICON = "Interface\\Icons\\INV_Crate_02" -- if the client has no icon for it

-- Tooltip shared by the minimap button and the addon compartment
function MB:FillTooltip(tt)
  tt:AddLine(ns.title, 1, 0.82, 0)
  local info = ns.Reputation:GetFactionInfo()
  local d = ns.Reputation:Get()
  if info then
    local color = info.side == "Alliance" and { 0.3, 0.56, 1 } or { 1, 0.25, 0.25 }
    if d then
      local progress = (d.need and d.need > 0) and ("%s / %s"):format(U.Commas(d.cur), U.Commas(d.need)) or ""
      tt:AddDoubleLine(ns.Reputation:FactionName() or info.name, d.standing .. "  " .. progress, color[1], color[2], color[3], 1, 1, 1)
    else
      tt:AddDoubleLine(ns.Reputation:FactionName() or info.name, L["not met yet"], color[1], color[2], color[3], 0.6, 0.6, 0.6)
    end
  else
    tt:AddLine(L["No supply faction until you choose Alliance or Horde."], 0.6, 0.6, 0.6, true)
  end
  local favor = ns.Reputation:GetFavor()
  W.DoubleLine(tt, ns.Reputation:FavorName(), favor and U.Commas(favor) or "?")
  W.DoubleLine(tt, L["Reputation gained today"], "+" .. U.Commas(ns.Reputation:GainedToday()))

  local s = ns.Writs:Summary()
  tt:AddLine(" ")
  tt:AddLine(L["Craftsman's Writs"], 1, 0.82, 0)
  W.DoubleLine(tt, L["Done on this character"], ("%d / %d"):format(s.done, s.total))
  W.DoubleLine(tt, L["Delivered today"], (L["%d  (+%d rep)"]):format(s.doneToday, s.repToday))
  W.DoubleLine(tt, L["Ready in your bags"], (L["%d  (+%d rep)"]):format(s.ready, s.readyRep))
  if s.tooLow > 0 then W.DoubleLine(tt, L["In bags, need a higher level"], tostring(s.tooLow)) end
  if s.spare > 0 then W.DoubleLine(tt, L["Spare copies (sell, or use a Forger's Quill)"], tostring(s.spare)) end
  local sealedText = ("%d / %d / %d"):format(s.sealed.J or 0, s.sealed.E or 0, s.sealed.A or 0)
  W.DoubleLine(tt, L["Sealed writs (J / E / A)"], sealedText)
  -- other reputation from the camp
  local S = ns.Data.SUPPLY
  if s.containers > 0 then W.DoubleLine(tt, L["Containers to hand in"], (L["%d  (+%d rep)"]):format(s.containers, s.containerRep)) end
  if s.receipts > 0 then W.DoubleLine(tt, U.LocalItemName(S.receipt, "Forged Delivery Receipt"), tostring(s.receipts)) end
  if s.quills > 0 then W.DoubleLine(tt, U.LocalItemName(S.quill, "Forger's Quill"), tostring(s.quills)) end
  -- Top ready writs with their reputation, grouped by zone
  local readyByZone, zones = {}, {}
  for _, writ in ipairs(ns.Writs:All()) do
    if ns.Inventory:GetWritCount(writ.itemID) > 0 and ns.Writs:CanDeliver(writ) then
      local zone = ns.Writs:ZoneText(writ.zone) or L["Unknown zone"]
      if not readyByZone[zone] then readyByZone[zone] = {}; zones[#zones + 1] = zone end
      table.insert(readyByZone[zone], writ)
    end
  end
  table.sort(zones)
  local lines = 0
  for _, zone in ipairs(zones) do
    for _, writ in ipairs(readyByZone[zone]) do
      if lines < 8 then
        local rep = ns.Writs:GetRep(writ) or 0
        local have = ns.Writs:HaveItemCount(writ)
        local item = (have >= (writ.qty or 1)) and U.Color(U.COLOR.green, L["item ready"]) or U.Color(U.COLOR.yellow, L["need item"])
        tt:AddDoubleLine("  " .. (writ.name and U.LocalItemName(ns.Items:GetID(writ.name), writ.name) or "?") .. U.Color(U.COLOR.gray, " - " .. zone), ("+%d  %s"):format(rep, item), 1, 1, 1, 0.4, 1, 0.4)
        lines = lines + 1
      end
    end
  end

  -- the one-time supply quests, while any is left (after the ready writs, which go with the counts)
  local quests, open = s.quests, false
  for _, step in ipairs(quests or {}) do if step.state ~= "done" then open = true end end
  if open then
    tt:AddLine(" ")
    tt:AddLine(L["One-time supply quests"], 1, 0.82, 0)
    for _, step in ipairs(quests) do
      W.DoubleLine(tt, ns.Writs:SupplyQuestName(step), ns.Writs:SupplyQuestStatus(step, quests))
    end
  end

  local c = ns.Crates:Summary()
  tt:AddLine(" ")
  tt:AddLine(L["Waylaid Crates"], 1, 0.82, 0)
  W.DoubleLine(tt, L["Sealed, ready to hand in"], (L["%d  (+%d Favor)"]):format(c.sealed, c.sealedFavor))
  W.DoubleLine(tt, L["To fill / fillable now"], ("%d / %d"):format(c.unfilled, c.fillable))
  if c.unread > 0 then W.DoubleLine(tt, L["Unread crates (read the label)"], tostring(c.unread)) end

  local scan = ns.Pricing:LastFullScan()
  tt:AddLine(" ")
  W.DoubleLine(tt, L["Last AH full scan"], U.Ago(scan))
  tt:AddLine(L["Left-click: open   Right-click: Waylaid Crates   Drag: move"], 0.5, 0.5, 0.5)
end

local function UpdatePosition()
  if not button then return end
  local angle = math.rad(ns.db.minimap.angle or 215)
  local radius = (Minimap:GetWidth() / 2) + 6
  local x, y = math.cos(angle) * radius, math.sin(angle) * radius
  local shape = GetMinimapShape and GetMinimapShape() or "ROUND"
  if shape == "SQUARE" then
    -- push onto the square edge
    local m = math.max(math.abs(math.cos(angle)), math.abs(math.sin(angle)))
    x, y = x / m * 0.75, y / m * 0.75
  end
  button:ClearAllPoints()
  button:SetPoint("CENTER", Minimap, "CENTER", x, y)
end

function MB:Create()
  if button or not Minimap then return end
  button = CreateFrame("Button", "HCraftMinimapButton", Minimap)
  button:SetSize(31, 31)
  button:SetFrameStrata("MEDIUM")
  button:SetFrameLevel(8)
  button:RegisterForClicks("LeftButtonUp", "RightButtonUp")
  button:RegisterForDrag("LeftButton")
  button:SetHighlightTexture("Interface\\Minimap\\UI-Minimap-ZoomButton-Highlight")
  local overlay = button:CreateTexture(nil, "OVERLAY")
  overlay:SetSize(53, 53)
  overlay:SetTexture("Interface\\Minimap\\MiniMap-TrackingBorder")
  overlay:SetPoint("TOPLEFT")
  local background = button:CreateTexture(nil, "BACKGROUND")
  background:SetSize(20, 20)
  background:SetTexture("Interface\\Minimap\\UI-Minimap-Background")
  background:SetPoint("TOPLEFT", 7, -5)
  -- the icon: the game's own Waylaid crate with an "H" (HCraft) on it
  local icon = button:CreateTexture(nil, "ARTWORK")
  icon:SetSize(18, 18)
  icon:SetPoint("TOPLEFT", 7, -5)
  local crate = U.ItemIcon(CRATE_ITEM)
  icon:SetTexture((crate and crate ~= 134400) and crate or CRATE_ICON)
  icon:SetTexCoord(0.08, 0.92, 0.08, 0.92) -- trims the icon's own border, as minimap icons do
  button.icon = icon
  local letter = button:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
  letter:SetPoint("CENTER", icon, "CENTER", 1, 0)
  local font = letter.GetFont and letter:GetFont()
  if font then letter:SetFont(font, 14, "THICKOUTLINE") end
  letter:SetTextColor(1, 0.82, 0)
  letter:SetText("H")
  button.letter = letter

  button:SetScript("OnClick", ns.Safe("minimap click", function(_, mouse)
    if mouse == "RightButton" then
      ns.UI.MainWindow:Toggle("crates")
    else
      ns.UI.MainWindow:Toggle()
    end
  end))
  button:SetScript("OnDragStart", function(self)
    self:SetScript("OnUpdate", function()
      local mx, my = Minimap:GetCenter()
      local px, py = GetCursorPosition()
      local scale = Minimap:GetEffectiveScale()
      px, py = px / scale, py / scale
      ns.db.minimap.angle = math.deg(math.atan2(py - my, px - mx))
      UpdatePosition()
    end)
  end)
  button:SetScript("OnDragStop", function(self) self:SetScript("OnUpdate", nil) end)
  button:SetScript("OnEnter", ns.Safe("minimap tooltip", function(self)
    GameTooltip:SetOwner(self, "ANCHOR_LEFT")
    MB:FillTooltip(GameTooltip)
    GameTooltip:Show()
  end))
  button:SetScript("OnLeave", function() GameTooltip:Hide() end)
  UpdatePosition()
  button:SetShown(not ns.db.minimap.hide)
end

function MB:SetShown(show)
  ns.db.minimap.hide = not show
  if button then button:SetShown(show) end
end

ns:Subscribe("LOGIN", function() MB:Create() end)

ns:AddCommand("minimap", L["show or hide the minimap button"], function()
  MB:SetShown(ns.db.minimap.hide)
  ns:Print(L["minimap button"], ns.db.minimap.hide and L["hidden"] or L["shown"])
end)

-- Addon compartment (the minimap's addon list) - names are set in the .toc
HCraft_OnAddonCompartmentClick = ns.Safe("compartment click", function(_, mouse)
  if mouse == "RightButton" then ns.UI.MainWindow:Toggle("crates") else ns.UI.MainWindow:Toggle() end
end)

HCraft_OnAddonCompartmentEnter = ns.Safe("compartment tooltip", function(_, owner)
  GameTooltip:SetOwner(owner or UIParent, "ANCHOR_LEFT")
  MB:FillTooltip(GameTooltip)
  GameTooltip:Show()
end)

function HCraft_OnAddonCompartmentLeave()
  GameTooltip:Hide()
end
