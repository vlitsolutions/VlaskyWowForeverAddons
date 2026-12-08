-- Main window: reputation header and three tabs (Craftsman's Writs, Waylaid Crates, Recipes).
local _, ns = ...
local L = ns.L
local U, W = ns.U, ns.UI.W

local MW = {}
ns.UI.MainWindow = MW

local frame, tabButtons, current = nil, {}, nil

function ns.UI.RegisterTab(def)
  ns.UI.Tabs[#ns.UI.Tabs + 1] = def
end

local function SavePosition()
  local point, _, relPoint, x, y = frame:GetPoint(1)
  local w, h = frame:GetSize()
  ns.db.window.point, ns.db.window.relPoint, ns.db.window.x, ns.db.window.y = point, relPoint, x, y
  ns.db.window.w, ns.db.window.h = w, h
end

local function RepBarText()
  local d = ns.Reputation:Get()
  local info = ns.Reputation:GetFactionInfo()
  if not info then
    return U.Color(U.COLOR.gray, L["Choose a faction to use the supply camps."])
  end
  local color = info.side == "Alliance" and U.COLOR.alliance or U.COLOR.horde
  local text = U.Color(color, ns.Reputation:FactionName() or info.name)
  if d then
    text = text .. "  " .. U.Color(U.COLOR.gold, d.standing)
    if d.need and d.need > 0 then
      text = text .. ("  %s / %s"):format(U.Commas(d.cur), U.Commas(d.need))
    end
  else
    text = text .. "  " .. U.Color(U.COLOR.gray, L["(not met yet)"])
  end
  return text, d
end

function MW:UpdateHeader()
  if not frame then return end
  local text, d = RepBarText()
  frame.repText:SetText(text)
  local bar = frame.repBar
  if d and d.need and d.need > 0 then
    bar:SetMinMaxValues(0, d.need)
    bar:SetValue(math.max(0, math.min(d.cur, d.need)))
    bar:Show()
  else
    bar:Hide()
  end
  local favor = ns.Reputation:GetFavor()
  local reset = U.SecondsUntilDailyReset()
  local today = ns.Reputation:GainedToday()
  local parts = {}
  parts[#parts + 1] = ns.Reputation:FavorName() .. ": " .. U.Color(U.COLOR.white, favor and U.Commas(favor) or "?")
  parts[#parts + 1] = L["Rep today: "] .. U.Color(U.COLOR.green, "+" .. U.Commas(today))
  if reset then parts[#parts + 1] = L["Daily reset in "] .. U.Color(U.COLOR.white, U.Duration(reset)) end
  -- reputation waiting in your bags at the camp
  local S = ns.Data.SUPPLY
  local containers = ns.Inventory:BagCount(S.container)
  if containers > 0 then
    parts[#parts + 1] = U.Color(U.COLOR.green, L["Containers to hand in: %d (+%d rep)"]:format(containers, containers * ns.Writs:ReceiptRep()))
  end
  if ns.Writs:LabelState() == "carried" then
    parts[#parts + 1] = U.Color(U.COLOR.yellow, L["Shipping Label in your bags: hand it in for +%s rep"]:format(U.Commas(S.labelRep)))
  end
  frame.infoText:SetText(table.concat(parts, "   "))
end

function MW:Select(id)
  if not frame then return end
  for _, def in ipairs(ns.UI.Tabs) do
    local selected = def.id == id
    if selected and not def.frame then
      def.frame = CreateFrame("Frame", nil, frame.content)
      def.frame:SetAllPoints(frame.content)
      def:Create(def.frame)
    end
    if def.frame then def.frame:SetShown(selected) end
    tabButtons[def.id]:SetSelected(selected)
    if selected then current = def end
  end
  ns.db.window.tab = id
  self:Refresh()
end

function MW:Refresh()
  if not frame or not frame:IsShown() then return end
  self:UpdateHeader()
  if current and current.frame and current.Refresh then current:Refresh() end
end

local function SetWaypointToCamp()
  local info = ns.Reputation:GetFactionInfo()
  if not info then return end
  if U.SetWaypoint(info.mapID, info.x / 100, info.y / 100) then
    ns:Print((L["waypoint set: %s (%.1f, %.1f)"]):format(info.camp, info.x, info.y))
    return
  end
  ns:Print((L["%s: %s at %.1f, %.1f"]):format(ns.Reputation:FactionName() or info.name, info.camp, info.x, info.y))
end

function MW:Create()
  if frame then return frame end
  frame = CreateFrame("Frame", "HCraftFrame", UIParent)
  local pos = ns.db.window
  frame:SetSize(pos.w or 1060, pos.h or 560) -- wide enough for every Writs column
  if pos.point then
    frame:SetPoint(pos.point, UIParent, pos.relPoint or pos.point, pos.x or 0, pos.y or 0)
  else
    frame:SetPoint("CENTER")
  end
  frame:SetFrameStrata("HIGH")
  frame:SetToplevel(true)
  frame:SetClampedToScreen(true)
  frame:EnableMouse(true)
  frame:SetMovable(true)
  frame:SetResizable(true)
  if frame.SetResizeBounds then frame:SetResizeBounds(760, 380, 1600, 1100) end
  frame:RegisterForDrag("LeftButton")
  frame:SetScript("OnDragStart", frame.StartMoving)
  frame:SetScript("OnDragStop", function() frame:StopMovingOrSizing(); SavePosition() end)
  W.Skin(frame)
  tinsert(UISpecialFrames, "HCraftFrame")

  local title = W.Text(frame, "GameFontNormalLarge", ns.title)
  title:SetPoint("TOPLEFT", 12, -10)
  local version = W.Text(frame, "GameFontDisableSmall", "v" .. ns.version)
  version:SetPoint("LEFT", title, "RIGHT", 6, -1)
  W.CloseButton(frame)

  frame.repText = W.Text(frame, "GameFontHighlight")
  frame.repText:SetPoint("TOPLEFT", 12, -34)
  local bar = CreateFrame("StatusBar", nil, frame)
  bar:SetStatusBarTexture(W.WHITE)
  bar:SetStatusBarColor(0.1, 0.6, 0.2)
  bar:SetSize(200, 8)
  bar:SetPoint("LEFT", frame.repText, "RIGHT", 10, 0)
  W.Skin(bar, { 0, 0, 0, 0.6 }, { 0.3, 0.3, 0.3, 1 })
  frame.repBar = bar
  frame.infoText = W.Text(frame, "GameFontHighlightSmall")
  frame.infoText:SetPoint("TOPLEFT", 12, -52)

  local camp = W.Button(frame, L["Waypoint to camp"], 130, 20, SetWaypointToCamp)
  camp:SetPoint("TOPRIGHT", -34, -30)

  -- tabs
  local x = 10
  for _, def in ipairs(ns.UI.Tabs) do
    local b = W.TabButton(frame, def.title, function() MW:Select(def.id) end)
    b:SetPoint("TOPLEFT", frame, "TOPLEFT", x, -70)
    x = x + b:GetWidth() + 4
    tabButtons[def.id] = b
  end

  frame.content = CreateFrame("Frame", nil, frame)
  frame.content:SetPoint("TOPLEFT", 10, -98)
  frame.content:SetPoint("BOTTOMRIGHT", -10, 10)

  -- resize grip
  local grip = CreateFrame("Button", nil, frame)
  grip:SetSize(14, 14)
  grip:SetPoint("BOTTOMRIGHT", -2, 2)
  grip:SetNormalTexture("Interface\\ChatFrame\\UI-ChatIM-SizeGrabber-Up")
  grip:SetHighlightTexture("Interface\\ChatFrame\\UI-ChatIM-SizeGrabber-Highlight")
  grip:SetPushedTexture("Interface\\ChatFrame\\UI-ChatIM-SizeGrabber-Down")
  grip:SetScript("OnMouseDown", function() frame:StartSizing("BOTTOMRIGHT") end)
  grip:SetScript("OnMouseUp", function() frame:StopMovingOrSizing(); SavePosition() end)

  frame:SetScript("OnShow", function() MW:Refresh() end)
  frame:SetScript("OnHide", function() W.ClosePopup() end)
  -- keep the reset timer ticking while open
  frame.elapsed = 0
  frame:SetScript("OnUpdate", function(self, elapsed)
    self.elapsed = self.elapsed + elapsed
    if self.elapsed > 1 then
      self.elapsed = 0
      MW:UpdateHeader()
    end
  end)
  frame:Hide()
  return frame
end

function MW:Toggle(tabID)
  if not ns.db then return end
  self:Create()
  if frame:IsShown() and not tabID then
    frame:Hide()
    return
  end
  frame:Show()
  self:Select(tabID or ns.db.window.tab or (ns.UI.Tabs[1] and ns.UI.Tabs[1].id))
end

function MW:IsShown()
  return frame and frame:IsShown()
end

-- Refresh whatever is visible when data changes (coalesced)
local refreshQueued
local function QueueRefresh()
  if refreshQueued then return end
  refreshQueued = true
  ns.After(0.2, function()
    refreshQueued = false
    MW:Refresh()
  end)
end
MW.QueueRefresh = QueueRefresh
for _, msg in ipairs({ "INVENTORY_UPDATED", "WRITS_UPDATED", "PRICES_UPDATED", "RECIPES_UPDATED", "CRATES_UPDATED",
                       "REPUTATION_UPDATED", "FAVOR_UPDATED", "ITEM_ID_LEARNED", "ITEM_NAMES_LOADED" }) do
  ns:Subscribe(msg, QueueRefresh)
end
