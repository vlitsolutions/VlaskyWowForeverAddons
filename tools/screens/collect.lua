-- Turns visible frames into a flat list of draw operations (in paint order) for the renderer.
local M = __mock

local LAYER = { BACKGROUND = 1, BORDER = 2, ARTWORK = 3, OVERLAY = 4, HIGHLIGHT = 99 }
local STRATA = { BACKGROUND = 1, LOW = 2, MEDIUM = 3, HIGH = 4, DIALOG = 5, FULLSCREEN = 6, FULLSCREEN_DIALOG = 7, TOOLTIP = 8 }

local function Alpha(o)
  local a, f = 1, o
  while f do
    a = a * (f.__alpha or 1)
    f = f.__parent
  end
  return a
end

local function Strata(f)
  while f do
    if f.__strataSet then return STRATA[f.__strata] or 3 end
    f = f.__parent
  end
  return 3
end

function __collect(roots)
  local ops = {}
  local function Emit(op) ops[#ops + 1] = op end
  local function Region(r)
    if not r.__shown or LAYER[r.__layer or "ARTWORK"] == 99 then return end
    local l, b, w, h = M.RectOf(r)
    if not l then return end
    local p = r.__points[1]
    if r.__kind == "FontString" then
      if not r.__text or r.__text == "" then return end
      Emit({ kind = "text", l = l, b = b, w = w, h = h, text = r.__text, font = r.__font or "GameFontHighlightSmall",
        size = r.__fontSize, flags = r.__fontFlags, color = r.__color, justifyH = r.__justifyH or "CENTER",
        justifyV = r.__justifyV, point = p and p.point or "CENTER", alpha = Alpha(r) })
    elseif r.__kind == "Texture" then
      if r.__colorTex then
        Emit({ kind = "rect", l = l, b = b, w = w, h = h, color = r.__colorTex, alpha = Alpha(r) })
      elseif r.__texture then
        Emit({ kind = "tex", l = l, b = b, w = w, h = h, tex = tostring(r.__texture), vertex = r.__vertex,
          rotation = r.__rotation, desat = r.__desaturated, alpha = Alpha(r) })
      end
    end
  end
  local function Visit(f)
    if not f.__shown then return end
    local l, b, w, h = M.RectOf(f)
    if l and f.__kind == "CheckButton" and f.__normalTex then
      Emit({ kind = "check", l = l, b = b, w = w, h = h, checked = f.__checked and true or false, alpha = Alpha(f) })
    end
    local regs = {}
    for _, r in ipairs(f.__regions or {}) do regs[#regs + 1] = r end
    table.sort(regs, function(a, c)
      local la, lc = LAYER[a.__layer or "ARTWORK"] or 3, LAYER[c.__layer or "ARTWORK"] or 3
      if la ~= lc then return la < lc end
      if (a.__sub or 0) ~= (c.__sub or 0) then return (a.__sub or 0) < (c.__sub or 0) end
      local ta, tc = a.__kind == "FontString" and 1 or 0, c.__kind == "FontString" and 1 or 0
      if ta ~= tc then return ta < tc end
      return (a.__seq or 0) < (c.__seq or 0)
    end)
    for _, r in ipairs(regs) do Region(r) end
    if l and f.__kind == "StatusBar" then
      local mn, mx = f.__min or 0, f.__max or 1
      local frac = (mx > mn) and math.max(0, math.min(1, ((f.__value or 0) - mn) / (mx - mn))) or 0
      Emit({ kind = "rect", l = l + 1, b = b + 1, w = math.max(0, (w - 2) * frac), h = h - 2,
        color = f.__barColor or { 0.1, 0.6, 0.2, 1 }, alpha = Alpha(f) })
    end
    if l and f.__kind == "Slider" then
      Emit({ kind = "rect", l = l + 2, b = b + h - 2 - math.min(40, h / 3), w = w - 4, h = math.min(40, h / 3),
        color = { 0.35, 0.35, 0.4, 1 }, alpha = Alpha(f) })
    end
    if l and f.__kind == "EditBox" and f.__text and f.__text ~= "" then
      local inset = f.__insets and f.__insets[1] or 4
      Emit({ kind = "text", l = l + inset, b = b, w = w - inset * 2, h = h, text = f.__text,
        font = f.__font or "GameFontHighlightSmall", justifyH = "LEFT", point = "LEFT", alpha = Alpha(f) })
    end
    local kids = {}
    for _, c in ipairs(f.__children or {}) do kids[#kids + 1] = c end
    table.sort(kids, function(a, c)
      local sa, sc = Strata(a), Strata(c)
      if sa ~= sc then return sa < sc end
      if (a.__level or 0) ~= (c.__level or 0) then return (a.__level or 0) < (c.__level or 0) end
      return (a.__seq or 0) < (c.__seq or 0)
    end)
    for _, c in ipairs(kids) do Visit(c) end
  end
  for _, root in ipairs(roots) do Visit(root) end
  return ops
end

-- rect of one frame, for the renderer's crop and callouts
function __rect(f)
  return { M.RectOf(f) }
end
