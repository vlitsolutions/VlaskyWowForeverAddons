-- Small UI kit built from plain frames and textures, so it doesn't depend on Blizzard templates
-- that Forever's interface may not ship.
local _, ns = ...
local U = ns.U

local W = {}
ns.UI.W = W
ns.UI.Tabs = ns.UI.Tabs or {}

W.ROW_HEIGHT = 18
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
  if onClick then b:SetScript("OnClick", onClick) end
  return b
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
  b:SetScript("OnClick", onClick)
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
    if onChange then onChange(self:GetChecked() and true or false) end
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
  local hint = W.Text(eb, "GameFontDisableSmall", "Search")
  hint:SetPoint("LEFT", 6, 0)
  eb:SetScript("OnEscapePressed", function(self) self:ClearFocus() end)
  eb:SetScript("OnEnterPressed", function(self) self:ClearFocus() end)
  eb:SetScript("OnTextChanged", function(self)
    local text = self:GetText() or ""
    hint:SetShown(text == "")
    if onChange then onChange(text) end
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
  popup = CreateFrame("Frame", "VlaskyCommercePopup", UIParent)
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
          if cb then cb(btn.item.value, btn.item.text) end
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
  dd:SetScript("OnClick", function(self)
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
  end)
  dd:HookScript("OnHide", function(self) if popup and popup.owner == self then ClosePopup() end end)
  return dd
end

---------------------------------------------------------------------------
-- Table: grouped, sortable, scrolling rows
--   columns = { { key, title, width (0 = fill), align, sortable } }
--   groups  = { { key, title (nil = no header), rows = { row, ... } } }
--   row     = { cells = { [key] = text }, sort = { [key] = value }, icon = texture, iconKey = key,
--               onEnter = fn(frame, row), onLeave = fn, onClick = fn(frame, row, button) }
---------------------------------------------------------------------------
local TableMixin = {}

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
  t.sortKey = opts.sortKey
  t.sortAsc = opts.sortAsc ~= false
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
      b:SetScript("OnClick", function()
        if t.sortKey == col.key then t.sortAsc = not t.sortAsc else t.sortKey, t.sortAsc = col.key, true end
        t:Rebuild()
      end)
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

  t.empty = W.Text(t.body, "GameFontDisable", opts.emptyText or "Nothing to show.", "CENTER")
  t.empty:SetPoint("CENTER")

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

  t:SetScript("OnSizeChanged", function() t:Layout() end)
  return t
end

function TableMixin:Layout()
  local width = self.header:GetWidth()
  if not width or width <= 0 then return end
  local fixed, fills = 0, 0
  for _, col in ipairs(self.columns) do
    if (col.width or 0) > 0 then fixed = fixed + col.width else fills = fills + 1 end
  end
  local fillWidth = fills > 0 and math.max(40, (width - fixed) / fills) or 0
  local x = 0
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
  for i, col in ipairs(self.columns) do
    local cell = rf.cells[col.key]
    local cx = self.colX[i]
    cell:ClearAllPoints()
    local left = cx.x + 4
    if i == 1 then left = left + 18 end -- room for the icon
    cell:SetPoint("LEFT", rf, "LEFT", left, 0)
    cell:SetWidth(math.max(10, cx.w - (left - cx.x) - 4))
  end
  rf.icon:ClearAllPoints()
  rf.icon:SetPoint("LEFT", rf, "LEFT", 3, 0)
end

function TableMixin:VisibleRows()
  local h = self.body:GetHeight() or 0
  return math.max(1, math.floor(h / self.rowHeight))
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
  rf.cells = {}
  for _, col in ipairs(self.columns) do
    local fs = rf:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    fs:SetJustifyH(col.align or "LEFT")
    fs:SetWordWrap(false)
    rf.cells[col.key] = fs
  end
  rf.headerText = rf:CreateFontString(nil, "OVERLAY", "GameFontNormal")
  rf.headerText:SetPoint("LEFT", 6, 0)
  rf.headerText:SetPoint("RIGHT", -6, 0)
  rf.headerText:SetJustifyH("LEFT")
  rf.headerText:SetWordWrap(false)
  rf:SetScript("OnEnter", function(frame)
    if frame.row and frame.row.onEnter then frame.row.onEnter(frame, frame.row) end
  end)
  rf:SetScript("OnLeave", function(frame)
    if frame.row and frame.row.onLeave then frame.row.onLeave(frame, frame.row) else GameTooltip:Hide() end
  end)
  rf:SetScript("OnClick", function(frame, button)
    local row = frame.row
    if not row then return end
    if row.isHeader then
      self.collapsed[row.key] = not self.collapsed[row.key]
      self:Rebuild()
    elseif row.onClick then
      row.onClick(frame, row, button)
    end
  end)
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
      for _, r in ipairs(rows) do flat[#flat + 1] = r end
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
  if not self.colX then return end
  local visible = self:VisibleRows()
  for i = 1, visible do
    local rf = self:GetRowFrame(i)
    local row = self.flat[i + self.offset]
    rf.row = row
    if row then
      if row.isHeader then
        for _, fs in pairs(rf.cells) do fs:SetText("") end
        rf.icon:Hide()
        local sign = self.collapsed[row.key] and "+ " or "- "
        rf.headerText:SetText(U.Color(U.COLOR.dim, sign) .. row.title)
        rf.headerText:Show()
        rf.bg:SetColorTexture(0.16, 0.13, 0.05, 0.9)
      else
        rf.headerText:Hide()
        for _, col in ipairs(self.columns) do
          rf.cells[col.key]:SetText(row.cells[col.key] or "")
        end
        if row.icon then
          rf.icon:SetTexture(row.icon)
          rf.icon:Show()
        else
          rf.icon:Hide()
        end
        local shade = ((i + self.offset) % 2 == 0) and 0.04 or 0
        rf.bg:SetColorTexture(1, 1, 1, shade)
      end
      rf:Show()
    else
      rf:Hide()
    end
  end
  for i = visible + 1, #self.rowFrames do self.rowFrames[i]:Hide() end
  self.empty:SetShown(#self.flat == 0)
end

---------------------------------------------------------------------------
-- Tooltip helpers
---------------------------------------------------------------------------
function W.TooltipItem(owner, itemID, extra)
  GameTooltip:SetOwner(owner, "ANCHOR_RIGHT")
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

function W.DoubleLine(tt, left, right, lr, lg, lb)
  tt:AddDoubleLine(left, right, lr or 1, lg or 0.82, lb or 0, 1, 1, 1)
end
