-- Small UI kit built from plain frames and textures, so it doesn't depend on Blizzard templates
-- that Forever's interface may not ship.
local _, ns = ...
local L = ns.L
local U = ns.U

local W = {}
ns.UI.W = W
ns.UI.Tabs = ns.UI.Tabs or {}

W.ROW_HEIGHT = 18
W.tables = {} -- every table, for /hcraft diag
W.WHITE = "Interface\\Buttons\\WHITE8x8"

local function HasTemplate(name)
  if C_XMLUtil and C_XMLUtil.GetTemplateInfo then
    return C_XMLUtil.GetTemplateInfo(name) ~= nil
  end
  return true
end
W.HasTemplate = HasTemplate

---------------------------------------------------------------------------
-- Panel: background + 1px border, no backdrop template needed
---------------------------------------------------------------------------
function W.Skin(frame, bg, border)
  bg = bg or { 0.05, 0.05, 0.06, 0.96 }
  border = border or { 0.28, 0.28, 0.32, 1 }
  if not frame.vcBg then
    frame.vcBg = frame:CreateTexture(nil, "BACKGROUND", nil, -8)
    frame.vcBg:SetAllPoints()
    frame.vcBorder = {}
    for i = 1, 4 do frame.vcBorder[i] = frame:CreateTexture(nil, "BORDER") end
    local b = frame.vcBorder
    b[1]:SetPoint("TOPLEFT"); b[1]:SetPoint("TOPRIGHT"); b[1]:SetHeight(1)
    b[2]:SetPoint("BOTTOMLEFT"); b[2]:SetPoint("BOTTOMRIGHT"); b[2]:SetHeight(1)
    b[3]:SetPoint("TOPLEFT"); b[3]:SetPoint("BOTTOMLEFT"); b[3]:SetWidth(1)
    b[4]:SetPoint("TOPRIGHT"); b[4]:SetPoint("BOTTOMRIGHT"); b[4]:SetWidth(1)
  end
  frame.vcBg:SetColorTexture(bg[1], bg[2], bg[3], bg[4] or 1)
  for i = 1, 4 do frame.vcBorder[i]:SetColorTexture(border[1], border[2], border[3], border[4] or 1) end
end

function W.Text(parent, font, text, justify)
  local fs = parent:CreateFontString(nil, "OVERLAY", font or "GameFontHighlightSmall")
  fs:SetJustifyH(justify or "LEFT")
  if text then fs:SetText(text) end
  return fs
end

---------------------------------------------------------------------------
-- Buttons
---------------------------------------------------------------------------
function W.Button(parent, text, width, height, onClick)
  local b
  if HasTemplate("UIPanelButtonTemplate") then
    b = CreateFrame("Button", nil, parent, "UIPanelButtonTemplate")
  else
    b = CreateFrame("Button", nil, parent)
    W.Skin(b, { 0.15, 0.12, 0.05, 1 }, { 0.5, 0.4, 0.1, 1 })
    local fs = b:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    fs:SetPoint("CENTER")
    b:SetFontString(fs)
    local hl = b:CreateTexture(nil, "HIGHLIGHT")
    hl:SetAllPoints()
    hl:SetColorTexture(1, 1, 1, 0.08)
  end
  b:SetSize(width or 100, height or 22)
  b:SetText(text or "")
  b.minWidth = width or 100
  W.FitButton(b)
  if onClick then b:SetScript("OnClick", ns.Safe("button " .. tostring(text), onClick)) end
  return b
end

-- Widen a button to fit its label (translations run longer), never below its designed width.
function W.FitButton(b)
  local fs = b.GetFontString and b:GetFontString()
  local w = fs and fs.GetStringWidth and fs:GetStringWidth()
  if type(w) == "number" and w > 0 then b:SetWidth(math.max(b.minWidth or 0, w + 20)) end
end

-- Flat tab button used in the main window and the auction house fallback.
function W.TabButton(parent, text, onClick, name)
  local b = CreateFrame("Button", name, parent)
  b:SetHeight(24)
  W.Skin(b, { 0.10, 0.10, 0.12, 1 }, { 0.30, 0.30, 0.34, 1 })
  local fs = b:CreateFontString(nil, "OVERLAY", "GameFontNormal")
  fs:SetPoint("CENTER")
  b:SetFontString(fs)
  b:SetText(text)
  b:SetWidth(math.max(90, fs:GetStringWidth() + 28))
  local hl = b:CreateTexture(nil, "HIGHLIGHT")
  hl:SetAllPoints()
  hl:SetColorTexture(1, 1, 1, 0.06)
  function b:SetSelected(selected)
    if selected then
      W.Skin(self, { 0.20, 0.16, 0.05, 1 }, { 0.80, 0.65, 0.20, 1 })
      fs:SetFontObject("GameFontHighlight")
    else
      W.Skin(self, { 0.10, 0.10, 0.12, 1 }, { 0.30, 0.30, 0.34, 1 })
      fs:SetFontObject("GameFontNormal")
    end
  end
  b:SetScript("OnClick", ns.Safe("tab " .. tostring(text), onClick))
  return b
end

function W.CloseButton(parent, onClick)
  local b
  if HasTemplate("UIPanelCloseButton") then
    b = CreateFrame("Button", nil, parent, "UIPanelCloseButton")
  else
    b = W.Button(parent, "x", 22, 22)
  end
  b:SetPoint("TOPRIGHT", parent, "TOPRIGHT", -2, -2)
  b:SetScript("OnClick", onClick or function() parent:Hide() end)
  return b
end

---------------------------------------------------------------------------
-- Checkbox
---------------------------------------------------------------------------
function W.Check(parent, label, onChange)
  local cb = CreateFrame("CheckButton", nil, parent)
  cb:SetSize(20, 20)
  cb:SetNormalTexture("Interface\\Buttons\\UI-CheckBox-Up")
  cb:SetPushedTexture("Interface\\Buttons\\UI-CheckBox-Down")
  cb:SetHighlightTexture("Interface\\Buttons\\UI-CheckBox-Highlight", "ADD")
  cb:SetCheckedTexture("Interface\\Buttons\\UI-CheckBox-Check")
  cb.label = W.Text(cb, "GameFontHighlightSmall", label)
  cb.label:SetPoint("LEFT", cb, "RIGHT", 1, 0)
  cb:SetHitRectInsets(0, -(cb.label:GetStringWidth() + 4), 0, 0)
  cb:SetScript("OnClick", function(self)
    if onChange then ns.Call("checkbox " .. tostring(label), onChange, self:GetChecked() and true or false) end
  end)
  function cb:GetFullWidth() return 22 + self.label:GetStringWidth() end
  return cb
end

---------------------------------------------------------------------------
-- Search box
---------------------------------------------------------------------------
function W.SearchBox(parent, width, onChange)
  local eb = CreateFrame("EditBox", nil, parent)
  eb:SetSize(width, 20)
  eb:SetAutoFocus(false)
  eb:SetFontObject("GameFontHighlightSmall")
  eb:SetTextInsets(6, 6, 0, 0)
  W.Skin(eb, { 0, 0, 0, 0.6 }, { 0.35, 0.35, 0.4, 1 })
  local hint = W.Text(eb, "GameFontDisableSmall", L["Search"])
  hint:SetPoint("LEFT", 6, 0)
  eb:SetScript("OnEscapePressed", function(self) self:ClearFocus() end)
  eb:SetScript("OnEnterPressed", function(self) self:ClearFocus() end)
  eb:SetScript("OnTextChanged", function(self)
    local text = self:GetText() or ""
    hint:SetShown(text == "")
    if onChange then ns.Call("search box", onChange, text) end
  end)
  return eb
end

---------------------------------------------------------------------------
-- Dropdown (one shared popup list)
---------------------------------------------------------------------------
local popup
local POPUP_ROWS = 22

local function ClosePopup()
  if popup then popup:Hide() end
end
W.ClosePopup = ClosePopup

local function EnsurePopup()
  if popup then return popup end
  popup = CreateFrame("Frame", "HCraftPopup", UIParent)
  popup:SetFrameStrata("FULLSCREEN_DIALOG")
  popup:SetClampedToScreen(true)
  popup:EnableMouse(true)
  popup:EnableMouseWheel(true)
  W.Skin(popup, { 0.04, 0.04, 0.05, 0.98 }, { 0.5, 0.45, 0.3, 1 })
  popup.buttons = {}
  popup.offset = 0
  -- click anywhere else closes it
  local catcher = CreateFrame("Button", nil, popup)
  catcher:SetFrameStrata("FULLSCREEN")
  catcher:SetAllPoints(UIParent)
  catcher:SetScript("OnClick", ClosePopup)
  popup.catcher = catcher
  popup:SetScript("OnHide", function() catcher:Hide() end)
  popup:SetScript("OnShow", function() catcher:Show() end)
  popup:SetScript("OnMouseWheel", function(self, delta)
    local maxOffset = math.max(0, #self.items - POPUP_ROWS)
    self.offset = math.min(maxOffset, math.max(0, self.offset - delta * 3))
    self:Render()
  end)
  function popup:Render()
    local items = self.items or {}
    local shown = math.min(#items, POPUP_ROWS)
    for i = 1, shown do
      local b = self.buttons[i]
      if not b then
        b = CreateFrame("Button", nil, self)
        b:SetHeight(16)
        b:SetPoint("TOPLEFT", 4, -4 - (i - 1) * 16)
        b:SetPoint("TOPRIGHT", -4, -4 - (i - 1) * 16)
        local fs = b:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        fs:SetPoint("LEFT", 4, 0)
        fs:SetPoint("RIGHT", -4, 0)
        fs:SetJustifyH("LEFT")
        b.text = fs
        local hl = b:CreateTexture(nil, "HIGHLIGHT")
        hl:SetAllPoints()
        hl:SetColorTexture(1, 0.82, 0, 0.15)
        self.buttons[i] = b
      end
      local item = items[i + self.offset]
      b.item = item
      if item.isTitle then
        b.text:SetText(U.Color(U.COLOR.gold, item.text))
        b:SetScript("OnClick", nil)
      else
        local mark = (item.value == self.current) and "|cffffd100> |r" or "   "
        b.text:SetText(mark .. item.text)
        b:SetScript("OnClick", function(btn)
          local cb = popup.onSelect
          ClosePopup()
          if cb then ns.Call("dropdown choice", cb, btn.item.value, btn.item.text) end
        end)
      end
      b:Show()
    end
    for i = shown + 1, #self.buttons do self.buttons[i]:Hide() end
    self:SetHeight(8 + shown * 16)
  end
  popup:Hide()
  return popup
end

-- getItems() -> { {value=, text=}, {text=, isTitle=true}, ... }; onSelect(value, text)
function W.Dropdown(parent, width, getItems, onSelect)
  local dd = W.Button(parent, "", width, 22)
  dd.value = nil
  local arrow = dd:CreateTexture(nil, "OVERLAY")
  arrow:SetTexture("Interface\\ChatFrame\\ChatFrameExpandArrow")
  arrow:SetSize(12, 12)
  arrow:SetPoint("RIGHT", -6, 0)
  arrow:SetRotation(-math.pi / 2)
  function dd:SetValue(value, text)
    self.value = value
    self:SetText(text or tostring(value))
  end
  dd:SetScript("OnClick", ns.Safe("dropdown", function(self)
    local p = EnsurePopup()
    if p:IsShown() and p.owner == self then ClosePopup(); return end
    p.owner = self
    p.items = getItems()
    p.current = self.value
    p.offset = 0
    p.onSelect = function(value, text)
      self:SetValue(value, text)
      if onSelect then onSelect(value, text) end
    end
    p:SetWidth(math.max(width, 160))
    p:ClearAllPoints()
    p:SetPoint("TOPLEFT", self, "BOTTOMLEFT", 0, -2)
    p:Show()
    p:Render()
  end))
  dd:HookScript("OnHide", function(self) if popup and popup.owner == self then ClosePopup() end end)
  return dd
end

---------------------------------------------------------------------------
-- Table: grouped, sortable, scrolling rows
--   columns = { { key, title, width (0 = fill), align, sortable, money, expander } }
--   groups  = { { key, title (nil = no header), rows = { row, ... } } }
--   row     = {
--     cells = { [key] = text }, sort = { [key] = value }, icon = texture,
--     money = { [key] = copper or { copper, color = hex, mark = "*" } }: money columns draw gold,
--       silver and copper in fixed slots so the units line up from row to row; cells[key] is
--       then drawn on the left of the cell (an item icon, say),
--     items = { [key] = itemID }: that cell shows the item's own tooltip; item = itemID: the whole row,
--     dim = true: greyed out (delivered today, ...),
--     children = { row, ... } + expandKey: a click shows / hides them under the row (the
--       expander column shows + / -),
--     onEnter = fn(frame, row), onLeave = fn, onClick = fn(frame, row, button, itemID under the cursor) }
---------------------------------------------------------------------------
local TableMixin = {}
local MARK_WIDTH = 8
-- Money cells work like Blizzard's auction house (MoneyDisplayFrame): silver and copper are
-- always shown, zeros too, each in a fixed slot; gold, when there is any, sits left of them.
-- Digits use a number font (Arial Narrow, equal-width digits), as Blizzard's prices do.
local COIN = {
  g = "|TInterface\\MoneyFrame\\UI-GoldIcon:11:11:1:0|t",
  s = "|TInterface\\MoneyFrame\\UI-SilverIcon:11:11:1:0|t",
  c = "|TInterface\\MoneyFrame\\UI-CopperIcon:11:11:1:0|t",
}
local function NumberFont()
  return (_G.Number12Font and "Number12Font") or "GameFontHighlightSmall"
end
W.NumberFont = NumberFont
local PLUS = "|TInterface\\Buttons\\UI-PlusButton-Up:12:12:0:0|t"
local MINUS = "|TInterface\\Buttons\\UI-MinusButton-Up:12:12:0:0|t"
local DIM = { 0.55, 0.55, 0.55 }

local function StripColors(text)
  return (tostring(text):gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", ""))
end

local function HexRGB(hex)
  if type(hex) ~= "string" or #hex < 6 then return 1, 1, 1 end
  return (tonumber(hex:sub(1, 2), 16) or 255) / 255, (tonumber(hex:sub(3, 4), 16) or 255) / 255, (tonumber(hex:sub(5, 6), 16) or 255) / 255
end

function W.Table(parent, columns, opts)
  opts = opts or {}
  local t = CreateFrame("Frame", nil, parent)
  for k, v in pairs(TableMixin) do t[k] = v end
  t.columns = columns
  t.rowHeight = opts.rowHeight or W.ROW_HEIGHT
  t.rowFrames = {}
  t.flat = {}
  t.groups = {}
  t.offset = 0
  t.collapsed = opts.collapsed or {}
  t.expanded = opts.expanded or {}
  t.expandAll = false
  t.sortKey = opts.sortKey
  t.sortAsc = opts.sortAsc ~= false
  t.name = opts.name or ("table " .. (#W.tables + 1))
  -- the row icon gets its own space left of the first column, so the first column keeps its
  -- full width (a 14px status icon in a squeezed cell shows as "...")
  t.gutter = opts.gutter or 18
  W.tables[#W.tables + 1] = t
  W.Skin(t, { 0, 0, 0, 0.35 }, { 0.22, 0.22, 0.26, 1 })

  -- header
  t.header = CreateFrame("Frame", nil, t)
  t.header:SetPoint("TOPLEFT", 1, -1)
  t.header:SetPoint("TOPRIGHT", -15, -1)
  t.header:SetHeight(20)
  local hbg = t.header:CreateTexture(nil, "BACKGROUND")
  hbg:SetAllPoints()
  hbg:SetColorTexture(0.12, 0.12, 0.14, 1)
  t.headerButtons = {}
  for i, col in ipairs(columns) do
    local b = CreateFrame("Button", nil, t.header)
    b:SetHeight(20)
    local fs = b:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    fs:SetPoint("LEFT", 4, 0)
    fs:SetPoint("RIGHT", -4, 0)
    fs:SetJustifyH(col.align or "LEFT")
    fs:SetText(col.title or "")
    b.text = fs
    b.col = col
    if col.sortable ~= false then
      local hl = b:CreateTexture(nil, "HIGHLIGHT")
      hl:SetAllPoints()
      hl:SetColorTexture(1, 1, 1, 0.06)
      b:SetScript("OnClick", ns.Safe("sort " .. tostring(col.key), function()
        if t.sortKey == col.key then t.sortAsc = not t.sortAsc else t.sortKey, t.sortAsc = col.key, true end
        t:Rebuild()
      end))
    end
    if col.tooltip then
      b:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_TOP")
        GameTooltip:SetText(col.title or "", 1, 0.82, 0)
        GameTooltip:AddLine(col.tooltip, 1, 1, 1, true)
        GameTooltip:Show()
      end)
      b:SetScript("OnLeave", function() GameTooltip:Hide() end)
    end
    t.headerButtons[i] = b
  end

  -- body
  t.body = CreateFrame("Frame", nil, t)
  t.body:SetPoint("TOPLEFT", t.header, "BOTTOMLEFT", 0, -1)
  t.body:SetPoint("BOTTOMRIGHT", -15, 1)
  t.body:EnableMouseWheel(true)
  t.body:SetScript("OnMouseWheel", function(_, delta) t:Scroll(-delta * 3) end)

  t.empty = W.Text(t.body, "GameFontDisable", opts.emptyText or L["Nothing to show."], "CENTER")
  t.empty:SetPoint("CENTER")
  t.empty:Hide() -- shown by Render once the table knows its size and has no rows

  -- scrollbar
  local sb = CreateFrame("Slider", nil, t)
  sb:SetOrientation("VERTICAL")
  sb:SetPoint("TOPRIGHT", -1, -22)
  sb:SetPoint("BOTTOMRIGHT", -1, 1)
  sb:SetWidth(13)
  W.Skin(sb, { 0.08, 0.08, 0.09, 1 }, { 0.2, 0.2, 0.24, 1 })
  sb:SetThumbTexture(W.WHITE)
  local thumb = sb:GetThumbTexture()
  thumb:SetColorTexture(0.45, 0.4, 0.25, 0.9)
  thumb:SetSize(11, 30)
  sb:SetMinMaxValues(0, 0)
  sb:SetValueStep(1)
  if sb.SetObeyStepOnDrag then sb:SetObeyStepOnDrag(true) end
  sb:SetScript("OnValueChanged", function(_, value)
    value = math.floor(value + 0.5)
    if value ~= t.offset then
      t.offset = value
      t:Render()
    end
  end)
  t.scrollbar = sb

  -- WoW sizes anchored frames lazily: until the first layout pass GetWidth() returns 0, and a
  -- child (the header) may still be unsized while our OnSizeChanged runs. So lay out from the
  -- size WoW hands us, again on show, and retry next frame if it's still unknown.
  t:SetScript("OnSizeChanged", ns.Safe("table size", function(self, w, h)
    if w and w > 0 then self.knownWidth = w end
    if h and h > 0 then self.knownHeight = h end
    self:Layout()
  end))
  t:SetScript("OnShow", ns.Safe("table show", function(self) self:Layout() end))
  return t
end



local HoverTick -- defined with the hover code below
local HEADER_INSET = 16 -- header: 1px left, 15px right (scrollbar)
local BODY_INSET = 23   -- body height = table height - header (20) - 3px of borders

-- The size from OnSizeChanged is the newest; the header's own width can lag a layout pass.
function TableMixin:Width()
  local w = self.knownWidth
  if w and w > HEADER_INSET then return w - HEADER_INSET end
  w = self.header:GetWidth()
  if w and w > 0 then return w end
  w = self:GetWidth()
  if w and w > HEADER_INSET then return w - HEADER_INSET end
  return nil
end

-- Try again next frame (WoW hasn't sized us yet); OnShow / OnSizeChanged also call Layout.
function TableMixin:RetryLayout()
  if self.retryPending then return end
  self.retries = (self.retries or 0) + 1
  if self.retries > 30 then return end
  self.retryPending = true
  ns.After(0, function()
    self.retryPending = false
    if not self.colX then self:Layout() end
  end, "table layout retry")
end

function TableMixin:Layout()
  local width = self:Width()
  if not width or width <= 0 then
    self:RetryLayout()
    return
  end
  self.retries = 0
  if not self.slotWidth then
    -- one coin slot: two digits, the coin icon and a gap, measured in the money font
    local fs = self.header:CreateFontString(nil, "OVERLAY", NumberFont())
    fs:SetText("00")
    local w = fs:GetStringWidth()
    fs:Hide()
    self.slotWidth = math.ceil(((w and w > 0) and w or 12) + 16)
  end
  local fixed, fills = 0, 0
  for _, col in ipairs(self.columns) do
    if (col.width or 0) > 0 then fixed = fixed + col.width else fills = fills + 1 end
  end
  local fillWidth = fills > 0 and math.max(40, (width - self.gutter - fixed) / fills) or 0
  local x = self.gutter
  self.colX = {}
  for i, col in ipairs(self.columns) do
    local w = (col.width or 0) > 0 and col.width or fillWidth
    self.colX[i] = { x = x, w = w }
    local b = self.headerButtons[i]
    b:ClearAllPoints()
    b:SetPoint("TOPLEFT", self.header, "TOPLEFT", x, 0)
    b:SetWidth(w)
    x = x + w
  end
  for _, rf in ipairs(self.rowFrames) do self:LayoutRow(rf) end
  self:Render()
end

function TableMixin:LayoutRow(rf)
  if not self.colX then return end
  local slot = self.slotWidth or 26
  for i, col in ipairs(self.columns) do
    local cell = rf.cells[col.key]
    local cx = self.colX[i]
    cell:ClearAllPoints()
    local left = cx.x + 4
    cell:SetPoint("LEFT", rf, "LEFT", left, 0)
    local w = math.max(10, cx.w - (left - cx.x) - 4)
    cell:SetWidth(w)
    local m = rf.money[col.key]
    if m then -- right to left: mark, copper, silver, gold (gold sizes to its text, so it's never cut)
      m.mark:ClearAllPoints()
      m.mark:SetPoint("RIGHT", rf, "LEFT", cx.x + cx.w - 3, 0)
      m.mark:SetWidth(MARK_WIDTH)
      m.c:ClearAllPoints(); m.c:SetPoint("RIGHT", m.mark, "LEFT", 0, 0); m.c:SetWidth(slot)
      m.s:ClearAllPoints(); m.s:SetPoint("RIGHT", m.c, "LEFT", 0, 0); m.s:SetWidth(slot)
      m.g:ClearAllPoints(); m.g:SetPoint("RIGHT", m.s, "LEFT", 0, 0); m.g:SetWidth(0)
    end
  end
  rf.icon:ClearAllPoints()
  rf.icon:SetPoint("LEFT", rf, "LEFT", 3, 0)
end

function TableMixin:IsExpanded(row)
  local key = row and row.expandKey
  if not key then return false end
  local v = self.expanded[key]
  if v == nil then return self.expandAll and true or false end
  return v
end

function TableMixin:VisibleRows()
  local h = self.knownHeight and (self.knownHeight - BODY_INSET)
  if not h or h <= 0 then h = self.body:GetHeight() or 0 end
  if h <= 0 then h = (self:GetHeight() or 0) - BODY_INSET end
  return math.max(1, math.floor(h / self.rowHeight))
end

-- While the mouse is over a row: which column is it over? Item cells (row.items[columnKey] = itemID)
-- show that item's plain game tooltip; the rest of the row shows the row's own tooltip.
function HoverTick(frame, elapsed)
  frame.hoverElapsed = (frame.hoverElapsed or 0) + elapsed
  if frame.hoverElapsed < 0.05 then return end
  frame.hoverElapsed = 0
  ns.Call("row hover", frame.tbl.UpdateHover, frame.tbl, frame)
end

function TableMixin:ColumnAt(frame)
  if not self.colX then return nil end
  local x = GetCursorPosition()
  local scale = frame:GetEffectiveScale()
  local left = frame:GetLeft()
  if not (x and scale and scale > 0 and left) then return nil end
  local rel = x / scale - left
  for i, cx in ipairs(self.colX) do
    if rel >= cx.x and rel < cx.x + cx.w then return self.columns[i] end
  end
  return nil
end

function TableMixin:UpdateHover(frame)
  local row = frame.row
  if not row or row.isHeader then return end
  local col = self:ColumnAt(frame)
  local itemID = (col and row.items and row.items[col.key]) or row.item
  local key = itemID and ("item:" .. itemID) or "row"
  if frame.hoverKey == key then return end
  frame.hoverKey = key
  if itemID then
    W.PlainItemTooltip(frame, itemID)
  elseif row.onEnter then
    row.onEnter(frame, row)
  end
end

function TableMixin:GetRowFrame(i)
  local rf = self.rowFrames[i]
  if rf then return rf end
  rf = CreateFrame("Button", nil, self.body)
  rf:SetHeight(self.rowHeight)
  rf:SetPoint("TOPLEFT", self.body, "TOPLEFT", 0, -(i - 1) * self.rowHeight)
  rf:SetPoint("TOPRIGHT", self.body, "TOPRIGHT", 0, -(i - 1) * self.rowHeight)
  rf:RegisterForClicks("LeftButtonUp", "RightButtonUp")
  rf.bg = rf:CreateTexture(nil, "BACKGROUND")
  rf.bg:SetAllPoints()
  local hl = rf:CreateTexture(nil, "HIGHLIGHT")
  hl:SetAllPoints()
  hl:SetColorTexture(1, 0.82, 0, 0.08)
  rf.icon = rf:CreateTexture(nil, "ARTWORK")
  rf.icon:SetSize(self.rowHeight - 3, self.rowHeight - 3)
  rf.cells, rf.money = {}, {}
  for _, col in ipairs(self.columns) do
    local fs = rf:CreateFontString(nil, "OVERLAY", col.number and NumberFont() or "GameFontHighlightSmall")
    fs:SetJustifyH(col.align or "LEFT")
    fs:SetWordWrap(false)
    if col.number and fs.SetShadowOffset then fs:SetShadowOffset(1, -1); fs:SetShadowColor(0, 0, 0, 1) end
    rf.cells[col.key] = fs
    if col.money then
      local m = {}
      for _, part in ipairs({ "g", "s", "c", "mark" }) do
        local f = rf:CreateFontString(nil, "OVERLAY", part == "mark" and "GameFontHighlightSmall" or NumberFont())
        f:SetJustifyH(part == "mark" and "LEFT" or "RIGHT")
        f:SetWordWrap(false)
        if f.SetShadowOffset then f:SetShadowOffset(1, -1); f:SetShadowColor(0, 0, 0, 1) end
        m[part] = f
      end
      rf.money[col.key] = m
    end
  end
  rf.headerText = rf:CreateFontString(nil, "OVERLAY", "GameFontNormal")
  rf.headerText:SetPoint("LEFT", 6, 0)
  rf.headerText:SetPoint("RIGHT", -6, 0)
  rf.headerText:SetJustifyH("LEFT")
  rf.headerText:SetWordWrap(false)
  rf.tbl = self
  rf:SetScript("OnEnter", ns.Safe("row tooltip", function(frame)
    frame.hoverKey = nil
    self:UpdateHover(frame)
    frame.hoverElapsed = 0
    frame:SetScript("OnUpdate", HoverTick)
  end))
  rf:SetScript("OnLeave", ns.Safe("row leave", function(frame)
    frame:SetScript("OnUpdate", nil)
    frame.hoverKey = nil
    if frame.row and frame.row.onLeave then frame.row.onLeave(frame, frame.row) else GameTooltip:Hide() end
  end))
  rf:SetScript("OnClick", ns.Safe("row click", function(frame, button)
    local row = frame.row
    if not row then return end
    if row.isHeader then
      self.collapsed[row.key] = not self.collapsed[row.key]
      self:Rebuild()
      return
    end
    local col = self:ColumnAt(frame)
    local itemID = (col and row.items and row.items[col.key]) or row.item
    local modified = (IsShiftKeyDown and IsShiftKeyDown()) or (IsControlKeyDown and IsControlKeyDown()) or (IsAltKeyDown and IsAltKeyDown())
    if row.children and #row.children > 0 and row.expandKey and button ~= "RightButton" and not modified then
      self.expanded[row.expandKey] = not self:IsExpanded(row)
      self:Rebuild()
    elseif row.onClick then
      row.onClick(frame, row, button, itemID)
    end
  end))
  self.rowFrames[i] = rf
  self:LayoutRow(rf)
  return rf
end

local function SortValue(row, key)
  local v = row.sort and row.sort[key]
  if v == nil then v = row.cells and row.cells[key] end
  return v
end

function TableMixin:SetGroups(groups)
  self.groups = groups or {}
  self:Rebuild()
end

function TableMixin:Rebuild()
  local flat = {}
  local key, asc = self.sortKey, self.sortAsc
  for _, g in ipairs(self.groups) do
    local rows = g.rows or {}
    if key then
      table.sort(rows, function(a, b)
        local va, vb = SortValue(a, key), SortValue(b, key)
        if va == vb then return (a.tiebreak or "") < (b.tiebreak or "") end
        if va == nil then return false end
        if vb == nil then return true end
        if type(va) ~= type(vb) then va, vb = tostring(va), tostring(vb) end
        if asc then return va < vb else return va > vb end
      end)
    end
    if g.title then
      flat[#flat + 1] = { isHeader = true, key = g.key, title = g.title, count = #rows }
    end
    if not (g.title and self.collapsed[g.key]) then
      for _, r in ipairs(rows) do
        flat[#flat + 1] = r
        if r.children and #r.children > 0 and self:IsExpanded(r) then
          for _, child in ipairs(r.children) do
            child.isChild = true
            flat[#flat + 1] = child
          end
        end
      end
    end
  end
  self.flat = flat
  local maxOffset = math.max(0, #flat - self:VisibleRows())
  if self.offset > maxOffset then self.offset = maxOffset end
  self.scrollbar:SetMinMaxValues(0, maxOffset)
  self.scrollbar:SetValue(self.offset)
  for i, b in ipairs(self.headerButtons) do
    local col = self.columns[i]
    local arrow = ""
    if col.key == key then arrow = asc and " |TInterface\\Buttons\\Arrow-Up-Up:10:10|t" or " |TInterface\\Buttons\\Arrow-Down-Up:10:10|t" end
    b.text:SetText((col.title or "") .. arrow)
  end
  self:Render()
end

function TableMixin:Scroll(delta)
  local maxOffset = math.max(0, #self.flat - self:VisibleRows())
  local value = math.min(maxOffset, math.max(0, self.offset + delta))
  self.scrollbar:SetValue(value)
end

function TableMixin:Render()
  if not self.colX then
    self:Layout() -- calls Render itself once the size is known
    return
  end
  local visible = self:VisibleRows()
  for i = 1, visible do
    local rf = self:GetRowFrame(i)
    local row = self.flat[i + self.offset]
    if rf.row ~= row then rf.hoverKey = nil end
    rf.row = row
    if row then
      if row.isHeader then
        for _, fs in pairs(rf.cells) do fs:SetText("") end
        for _, m in pairs(rf.money) do for _, f in pairs(m) do f:Hide() end end
        rf.icon:Hide()
        local sign = self.collapsed[row.key] and "+ " or "- "
        rf.headerText:SetText(U.Color(U.COLOR.dim, sign) .. row.title)
        rf.headerText:Show()
        rf.bg:SetColorTexture(0.16, 0.13, 0.05, 0.9)
      else
        rf.headerText:Hide()
        self:RenderCells(rf, row)
        if row.icon then
          rf.icon:SetTexture(row.icon)
          if rf.icon.SetDesaturated then rf.icon:SetDesaturated(row.dim and true or false) end
          rf.icon:SetAlpha(row.dim and 0.6 or 1)
          rf.icon:Show()
        else
          rf.icon:Hide()
        end
        if row.isChild then
          rf.bg:SetColorTexture(0.9, 0.75, 0.3, 0.06)
        else
          local shade = ((i + self.offset) % 2 == 0) and 0.04 or 0
          rf.bg:SetColorTexture(1, 1, 1, shade)
        end
      end
      rf:Show()
    else
      rf:Hide()
    end
  end
  for i = visible + 1, #self.rowFrames do self.rowFrames[i]:Hide() end
  self.empty:SetShown(#self.flat == 0)
end

function TableMixin:RenderCells(rf, row)
  local dim = row.dim
  for _, col in ipairs(self.columns) do
    local fs = rf.cells[col.key]
    local text = row.cells[col.key] or ""
    if col.expander and row.children and #row.children > 0 then
      text = (self:IsExpanded(row) and MINUS or PLUS) .. " " .. text
    end
    if dim then text = StripColors(text) end
    local m = rf.money[col.key]
    local value = row.money and row.money[col.key]
    if m then
      if value ~= nil then
        local copper, color, mark = value, nil, nil
        if type(value) == "table" then copper, color, mark = value[1] or value.copper, value.color, value.mark end
        local g, s, c, negative = U.MoneyPartsAll(copper)
        local minus = negative and "-" or ""
        m.g:SetText(g and (minus .. U.Commas(g) .. COIN.g) or "")
        m.s:SetText((g and "" or minus) .. s .. COIN.s)
        m.c:SetText(c .. COIN.c)
        m.mark:SetText(mark or "")
        local r, gr, b = HexRGB(color or "ffffff")
        if dim then r, gr, b = DIM[1], DIM[2], DIM[3] end
        for _, part in ipairs({ m.g, m.s, m.c }) do
          part:SetTextColor(r, gr, b)
          part:SetAlpha(dim and 0.75 or 1)
          part:Show()
        end
        m.mark:SetTextColor(1, 0.35, 0.35)
        m.mark:Show()
        fs:SetJustifyH("LEFT")
      else
        for _, f in pairs(m) do f:Hide() end
        fs:SetJustifyH(col.align or "LEFT")
      end
    end
    fs:SetText(text)
    if dim then fs:SetTextColor(DIM[1], DIM[2], DIM[3]) else fs:SetTextColor(1, 1, 1) end
    fs:SetAlpha(dim and 0.75 or 1)
  end
end

---------------------------------------------------------------------------
-- Tooltip helpers
---------------------------------------------------------------------------
-- Item tooltips anywhere in the game (bags, AH, chat links). fn(tooltip, itemID).
-- Our own row tooltips already show these details, so the hook skips the item they display.
local ownTooltip = { owner = nil, itemID = nil }

function W.OnItemTooltip(fn)
  local function Run(tt, data)
    if tt ~= GameTooltip and tt ~= ItemRefTooltip then return end
    if tt.IsForbidden and tt:IsForbidden() then return end
    local id = data and data.id
    if not id and tt.GetItem then
      local _, link = tt:GetItem()
      id = U.ItemIDFromLink(link)
    end
    if not id or U.IsSecret(id) or type(id) ~= "number" then return end
    if tt == GameTooltip and ownTooltip.itemID == id and tt.GetOwner and tt:GetOwner() == ownTooltip.owner then return end
    fn(tt, id)
  end
  if TooltipDataProcessor and TooltipDataProcessor.AddTooltipPostCall and Enum and Enum.TooltipDataType then
    TooltipDataProcessor.AddTooltipPostCall(Enum.TooltipDataType.Item, function(tt, data) ns.Call("item tooltip", Run, tt, data) end)
    return true
  end
  if GameTooltip and GameTooltip.HookScript then
    return pcall(GameTooltip.HookScript, GameTooltip, "OnTooltipSetItem", function(tt) ns.Call("item tooltip", Run, tt) end)
  end
  return false
end

-- The item's own game tooltip, without our extra lines.
function W.PlainItemTooltip(owner, itemID)
  GameTooltip:SetOwner(owner, "ANCHOR_RIGHT")
  ownTooltip.owner, ownTooltip.itemID = owner, itemID
  if GameTooltip.SetItemByID then GameTooltip:SetItemByID(itemID) end
  GameTooltip:Show()
end

function W.TooltipItem(owner, itemID, extra)
  GameTooltip:SetOwner(owner, "ANCHOR_RIGHT")
  ownTooltip.owner, ownTooltip.itemID = owner, itemID
  if itemID and GameTooltip.SetItemByID then
    GameTooltip:SetItemByID(itemID)
  end
  if extra then
    GameTooltip:AddLine(" ")
    extra(GameTooltip)
  end
  GameTooltip:Show()
end

function W.LinkInChat(itemID)
  local link = U.ItemLink(itemID)
  if not link then return false end
  local insert = (ChatFrameUtil and ChatFrameUtil.InsertLink) or ChatEdit_InsertLink
  return insert and insert(link)
end

-- Shift-click on an item, as in your bags: into the chat line you're typing, or with the auction
-- house open into its search (Blizzard's Buy view, searched by the item's name), else a chat link.
function W.ShiftClickItem(itemID)
  if not itemID then return false end
  local active = ChatFrameUtil and ChatFrameUtil.GetActiveWindow and ChatFrameUtil.GetActiveWindow()
  if not active and ChatEdit_GetActiveWindow then active = ChatEdit_GetActiveWindow() end
  if not active and ns.AH and ns.AH:IsOpen() and ns.UI.AuctionTabs and ns.UI.AuctionTabs.SearchFor then
    local name = U.ItemName(itemID)
    if name then
      if ns.UI.AuctionTabs:SearchFor(name) then return true end
    else -- name not loaded yet: search once it arrives
      ns.Items:Load(itemID, function(_, loaded) ns.UI.AuctionTabs:SearchFor(loaded) end)
      return true
    end
  end
  return W.LinkInChat(itemID)
end

function W.DoubleLine(tt, left, right, lr, lg, lb)
  tt:AddDoubleLine(left, right, lr or 1, lg or 0.82, lb or 0, 1, 1, 1)
end

---------------------------------------------------------------------------
-- /hcraft diag: every table's size and what it drew
---------------------------------------------------------------------------
ns:AddDiagnostic("tables", function()
  for _, t in ipairs(W.tables) do
    local rendered = 0
    for _, rf in ipairs(t.rowFrames) do
      if rf:IsShown() and rf.row then rendered = rendered + 1 end
    end
    ns:Log("UI", ("table '%s': visible=%s size=%sx%s (OnSizeChanged %sx%s) columns=%s rows=%d drawn=%d offset=%d empty-text=%s"):format(
      t.name, tostring(t:IsVisible()), tostring(math.floor(t:GetWidth() or 0)), tostring(math.floor(t:GetHeight() or 0)),
      tostring(t.knownWidth and math.floor(t.knownWidth)), tostring(t.knownHeight and math.floor(t.knownHeight)),
      t.colX and "laid out" or "NOT laid out", #t.flat, rendered, t.offset, tostring(t.empty:IsShown())))
  end
end)
