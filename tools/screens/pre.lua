-- Loaded after wow_mock.lua and before the addon: records what the renderer needs (regions,
-- fonts, colours, textures) that the test mock doesn't keep, and measures text with the fonts
-- the renderer draws with, so the addon lays its widgets out for those fonts.
local M = __mock

local Methods
do
  local index = getmetatable(UIParent).__index
  for i = 1, 20 do
    local name, value = debug.getupvalue(index, i)
    if name == "Methods" then Methods = value break end
    if not name then break end
  end
end
assert(Methods, "mock Methods table not found")

local seq = 0
local function Seq() seq = seq + 1; return seq end

local CreateTexture, CreateFontString = Methods.CreateTexture, Methods.CreateFontString
function Methods:CreateTexture(name, layer, inherits, sublevel)
  local o = CreateTexture(self, name)
  o.__layer, o.__sub, o.__seq = layer or "ARTWORK", sublevel or 0, Seq()
  self.__regions = self.__regions or {}
  table.insert(self.__regions, o)
  return o
end
function Methods:CreateFontString(name, layer, template)
  local o = CreateFontString(self, name)
  o.__layer, o.__sub, o.__seq, o.__font = layer or "ARTWORK", 0, Seq(), template
  self.__regions = self.__regions or {}
  table.insert(self.__regions, o)
  return o
end

local NewFrame = CreateFrame
function CreateFrame(kind, name, parent, template)
  local f = NewFrame(kind, name, parent, template)
  f.__seq = Seq()
  return f
end

local FitLater
function Methods:SetFontObject(fo)
  self.__font = type(fo) == "table" and (fo.__name or fo.__font) or fo
  if FitLater then FitLater(self) end
end
function Methods:SetFont(_, size, flags) self.__fontSize, self.__fontFlags = size, flags; if FitLater then FitLater(self) end end
function Methods:GetFont() return "Fonts\\FRIZQT__.TTF", self.__fontSize or 12, self.__fontFlags or "" end
function Methods:SetJustifyH(j) self.__justifyH = j end
function Methods:SetJustifyV(j) self.__justifyV = j end
function Methods:SetTexture(t) self.__texture, self.__colorTex = t, nil end
function Methods:GetTexture() return self.__texture end
function Methods:SetColorTexture(r, g, b, a) self.__colorTex, self.__texture = { r, g, b, a or 1 }, nil end
function Methods:SetVertexColor(r, g, b, a) self.__vertex = { r, g, b, a or 1 } end
function Methods:SetTexCoord(...) self.__texcoord = { ... } end
function Methods:SetRotation(r) self.__rotation = r end
function Methods:SetDrawLayer(layer, sub) self.__layer, self.__sub = layer, sub or 0 end
function Methods:SetNormalTexture(t) self.__normalTex = t end
function Methods:SetCheckedTexture(t) self.__checkedTex = t end
function Methods:SetThumbTexture(t)
  local thumb = self:GetThumbTexture()
  thumb.__texture = t
end
local SetFrameStrata = Methods.SetFrameStrata
function Methods:SetFrameStrata(s) SetFrameStrata(self, s); self.__strataSet = true end
function Methods:SetStatusBarColor(r, g, b, a) self.__barColor = { r, g, b, a or 1 } end
function Methods:SetTextInsets(l, r) self.__insets = { l or 0, r or 0 } end
function Methods:SetShadowOffset(x, y) self.__shadow = { x, y } end

-- a font string without a set width is as wide as its text (the mock keeps 0), so anchors to
-- its edges work; a button's text is drawn by its font string, as in the client
local FONT_HEIGHT = { GameFontNormalLarge = 16, GameFontHighlightLarge = 16, GameFontNormal = 12, GameFontHighlight = 12,
  GameFontDisable = 12, Number12Font = 12, GameFontNormalHuge = 20 }
local SetWidth, SetSize = Methods.SetWidth, Methods.SetSize
function Methods:SetWidth(w) self.__fixedW = true; SetWidth(self, w) end
function Methods:SetSize(w, h) self.__fixedW = true; SetSize(self, w, h) end
local function FitText(fs)
  if fs.__kind ~= "FontString" or fs.__fixedW then return end
  fs.__w = __measure(fs.__font or "GameFontHighlightSmall", fs.__text or "", fs.__fontSize or 0)
  fs.__h = fs.__fontSize or FONT_HEIGHT[fs.__font or ""] or 10
  fs.__rect = nil
end
FitLater = function(fs) FitText(fs) end
local SetText = Methods.SetText
function Methods:SetText(t)
  SetText(self, t)
  FitText(self)
  if self.__fs and self.__fs ~= self then SetText(self.__fs, t); FitText(self.__fs) end
end
local SetFontString = Methods.SetFontString
function Methods:SetFontString(fs)
  SetFontString(self, fs)
  if fs and self.__text and self.__text ~= "" then SetText(fs, self.__text) end
end

-- measured with the renderer's fonts (a Python function)
function Methods:GetStringWidth()
  return __measure(self.__font or "GameFontHighlightSmall", self.__text or "", self.__fontSize or 0)
end
function Methods:GetUnboundedStringWidth() return self:GetStringWidth() end

-- item icons: a file ID the renderer can map back to the item
local ICON_BASE = 50000000
C_Item.GetItemIconByID = function(id) return id and (ICON_BASE + id) or nil end
GetItemIcon = C_Item.GetItemIconByID
M.ICON_BASE = ICON_BASE

-- tooltips keep each line's colours (the mock keeps only the text)
local TT = GameTooltip
local AddLine, AddDoubleLine, SetTextTT, SetOwner = TT.AddLine, TT.AddDoubleLine, TT.SetText, TT.SetOwner
function TT:SetOwner(...) self.rich = {}; return SetOwner(self, ...) end
function TT:AddLine(text, r, g, b)
  self.rich = self.rich or {}
  table.insert(self.rich, { left = tostring(text), lc = r and { r, g, b } or nil })
  return AddLine(self, text)
end
function TT:AddDoubleLine(a, b, lr, lg, lb, rr, rg, rb)
  self.rich = self.rich or {}
  table.insert(self.rich, { left = tostring(a), right = tostring(b), lc = lr and { lr, lg, lb } or nil, rc = rr and { rr, rg, rb } or nil })
  return AddDoubleLine(self, a, b)
end
function TT:SetText(text, r, g, b)
  self.rich = { { left = tostring(text), lc = r and { r, g, b } or nil } }
  return SetTextTT(self, text)
end
local QUALITY = { [0] = { 0.62, 0.62, 0.62 }, [1] = { 1, 1, 1 }, [2] = { 0.12, 1, 0 }, [3] = { 0, 0.44, 0.87 }, [4] = { 0.64, 0.21, 0.93 } }
local SetItemByID = TT.SetItemByID
function TT:SetItemByID(id)
  local it = M.items[id]
  self.rich = { { left = it and it.name or ("item " .. id), lc = QUALITY[it and it.quality or 1] } }
  return SetItemByID(self, id)
end
