-- Minimal World of Warcraft API mock so the addon's logic and UI code can run outside the game.
-- It is permissive: unknown frame methods (PascalCase) are no-ops, unknown fields are nil.
local M = {}
__mock = M

M.serverTime = 1796800000 -- 2026-12-09, after the writ hotfixes of December 8
M.gameTime = 1000
M.timers = {}
M.eventFrames = {}
M.printed = {}
M.faction = "Alliance"
M.npc = nil
M.zone = "Redridge Mountains"
M.money = 100000
M.favor = 40
M.resetIn = 6 * 3600
M.items = {}        -- [itemID] = { name, cached = bool, icon }
M.bags = {}         -- [bag] = { [slot] = { itemID, count, questID, tooltip = {lines} } }
M.bank = {}         -- [itemID] = count
M.factions = {}     -- [factionID] = data
M.completed = {}    -- [questID] = true
M.questTitles = {}
M.questID = 0
M.questRewards = {}
M.questChoices = {} -- items offered as a choice in the quest window
M.level = 60        -- UnitLevel("player")
M.loot = {}         -- { guid, ... }
M.guidItems = {}
M.merchant = {}     -- { { name, itemID, cost, costLink, tooltip = {lines} } }
M.auctions = {}     -- replicate entries: { name, count, buyout, itemID, hasAll }
M.searchResults = {}-- [itemID] = { commodity = bool, list = { {unitPrice, quantity} } } or false = no answer
M.sentSearches = {}
M.replicateRequests = 0
M.templates = false -- false: report no Blizzard templates (tests our fallbacks)

---------------------------------------------------------------------------
-- basics
---------------------------------------------------------------------------
function GetServerTime() return M.serverTime end
function GetTime() return M.gameTime end
function time() return M.serverTime end
function print(...)
  local t = {}
  for i = 1, select("#", ...) do t[#t + 1] = tostring((select(i, ...))) end
  M.printed[#M.printed + 1] = table.concat(t, " ")
end
function strtrim(s) return (s:gsub("^%s+", ""):gsub("%s+$", "")) end
function wipe(t) for k in pairs(t) do t[k] = nil end return t end
tinsert, tremove, format = table.insert, table.remove, string.format
function securecallfunction(fn, ...) return fn(...) end
function issecretvalue() return false end
function IsShiftKeyDown() return M.shift or false end
function IsControlKeyDown() return false end
function IsAltKeyDown() return M.alt or false end
M.cursorX, M.cursorY = 100, 100
function GetCursorPosition() return M.cursorX, M.cursorY end
math.atan2 = math.atan2 or math.atan

C_Timer = {}
function C_Timer.After(delay, fn) M.timers[#M.timers + 1] = { at = M.gameTime + (delay or 0), fn = fn } end
function C_Timer.NewTimer(delay, fn)
  local t = { at = M.gameTime + delay, fn = fn }
  function t:Cancel() self.cancelled = true end
  M.timers[#M.timers + 1] = t
  return t
end

-- run every timer that is due, repeatedly, advancing time by `seconds`
function M.Advance(seconds)
  local target = M.gameTime + (seconds or 0)
  local guard = 0
  while true do
    guard = guard + 1
    if guard > 200000 then error("timer loop runaway") end
    local nextIndex, nextAt
    for i, t in ipairs(M.timers) do
      if t.at <= target and (not nextAt or t.at < nextAt) then nextIndex, nextAt = i, t.at end
    end
    if not nextIndex then break end
    local t = table.remove(M.timers, nextIndex)
    if t.at > M.gameTime then
      M.serverTime = M.serverTime + math.floor(t.at - M.gameTime)
      M.gameTime = t.at
    end
    if not t.cancelled then t.fn() end
    if M.layoutDirty then M.Layout() end
  end
  M.serverTime = M.serverTime + math.floor(target - M.gameTime)
  M.gameTime = target
  M.Layout()
  -- one frame update: OnUpdate scripts of visible frames get the elapsed time
  local n = #M.frames
  for i = 1, n do
    local f = M.frames[i]
    local s = f.__scripts.OnUpdate
    if s and f:IsVisible() then s(f, seconds or 0) end
  end
end

---------------------------------------------------------------------------
-- frames
--
-- Geometry works like the client: frames are positioned by anchors and laid out lazily. A frame
-- sized only by its anchors reports width/height 0 and nil edges until the next layout pass
-- (M.Layout, run by M.Advance), and OnSizeChanged fires during that pass, parents first.
---------------------------------------------------------------------------
local SCREEN_W, SCREEN_H = 1920, 1080
local Methods = {}
local FrameMT = {
  __index = function(self, key)
    local m = Methods[key]
    if m then return m end
    if type(key) == "string" and key:match("^%u") then
      return function() return nil end
    end
    return nil
  end,
}

local REGION_KINDS = { Texture = true, FontString = true, AnimationGroup = true }

local function NewObject(kind, name, parent)
  local o = setmetatable({ __kind = kind, __name = name, __parent = parent, __scripts = {}, __hooks = {},
    __shown = true, __text = "", __w = nil, __h = nil, __value = 0, __min = 0, __max = 0,
    __points = {}, __children = {}, __strata = "MEDIUM",
    __level = (parent and parent.__level or 0) + 1 }, FrameMT)
  if name then _G[name] = o end
  return o
end
M.NewObject = NewObject
M.frames = {}

function CreateFrame(kind, name, parent, template)
  local f = NewObject(kind or "Frame", name, parent)
  f.__template = template
  if parent then table.insert(parent.__children, f) end
  M.frames[#M.frames + 1] = f
  M.layoutDirty = true
  return f
end

function Methods:CreateTexture(name) return NewObject("Texture", name, self) end
function Methods:CreateFontString(name) return NewObject("FontString", name, self) end
function Methods:CreateAnimationGroup() return NewObject("AnimationGroup", nil, self) end
function Methods:GetThumbTexture() self.__thumb = self.__thumb or NewObject("Texture", nil, self); return self.__thumb end
function Methods:GetParent() return self.__parent end
function Methods:SetParent(p)
  local old = self.__parent
  if old and old.__children then
    for i, c in ipairs(old.__children) do if c == self then table.remove(old.__children, i) break end end
  end
  self.__parent = p
  if p and not REGION_KINDS[self.__kind] then table.insert(p.__children, self) end
end
function Methods:GetChildren() return unpack(self.__children) end
function Methods:GetNumChildren() return #self.__children end
function Methods:GetName() return self.__name end
function Methods:GetObjectType() return self.__kind end
function Methods:IsObjectType(t)
  local k = self.__kind
  if k == t then return true end
  if t == "Button" and k == "CheckButton" then return true end
  if t == "Frame" and not REGION_KINDS[k] then return true end
  return false
end

-- anchors -------------------------------------------------------------------
local function Invalidate(self)
  self.__rect = nil
  if not REGION_KINDS[self.__kind] then M.layoutDirty = true end
end

function Methods:SetPoint(point, a, b, c, d)
  local rel, relPoint, x, y
  if type(a) == "number" then
    x, y = a, b
  else
    rel = a
    if type(b) == "string" then relPoint, x, y = b, c, d
    elseif type(b) == "number" then x, y = b, c end
  end
  if type(rel) == "string" then rel = _G[rel] end
  rel = rel or self.__parent or UIParent
  relPoint = relPoint or point
  for i, p in ipairs(self.__points) do
    if p.point == point then table.remove(self.__points, i) break end
  end
  table.insert(self.__points, { point = point, rel = rel, relPoint = relPoint, x = x or 0, y = y or 0 })
  Invalidate(self)
end
function Methods:ClearAllPoints() self.__points = {}; Invalidate(self) end
function Methods:SetAllPoints(rel)
  if type(rel) == "string" then rel = _G[rel] end
  rel = rel or self.__parent or UIParent
  self.__points = {}
  self:SetPoint("TOPLEFT", rel, "TOPLEFT", 0, 0)
  self:SetPoint("BOTTOMRIGHT", rel, "BOTTOMRIGHT", 0, 0)
end
function Methods:GetNumPoints() return #self.__points end
function Methods:GetPoint(i)
  local p = self.__points[i or 1]
  if p then return p.point, p.rel, p.relPoint, p.x, p.y end
end

local function Frac(point)
  local fx = point:find("LEFT") and 0 or (point:find("RIGHT") and 1 or 0.5)
  local fy = point:find("TOP") and 1 or (point:find("BOTTOM") and 0 or 0.5)
  return fx, fy
end

-- left, bottom, width, height from the anchors (nil if not anchored to something laid out)
local memo
local function ComputeRect(f, depth)
  if f == UIParent then return 0, 0, SCREEN_W, SCREEN_H end
  if memo and memo[f] then return unpack(memo[f]) end
  depth = (depth or 0) + 1
  if depth > 60 or #f.__points == 0 then return nil end
  local left, right, cx, top, bottom, cy
  for _, p in ipairs(f.__points) do
    local rl, rb, rw, rh = ComputeRect(p.rel, depth)
    if not rl then return nil end
    local rfx, rfy = Frac(p.relPoint)
    local tx, ty = rl + rw * rfx + p.x, rb + rh * rfy + p.y
    local fx, fy = Frac(p.point)
    if fx == 0 then left = tx elseif fx == 1 then right = tx else cx = tx end
    if fy == 0 then bottom = ty elseif fy == 1 then top = ty else cy = ty end
  end
  local w, h
  if left and right then w = right - left
  else
    w = f.__w or 0
    if not left then
      if right then left = right - w elseif cx then left = cx - w / 2 end
    end
  end
  if top and bottom then h = top - bottom
  else
    h = f.__h or 0
    if not bottom then
      if top then bottom = top - h elseif cy then bottom = cy - h / 2 end
    end
  end
  if not left or not bottom then return nil end
  if memo then memo[f] = { left, bottom, w, h } end
  return left, bottom, w, h
end

-- Rect of any frame or region from its anchors (left, bottom, width, height), for tools.
function M.RectOf(f)
  memo = {}
  local l, b, w, h = ComputeRect(f)
  memo = nil
  return l, b, w, h
end

-- One layout pass over visible frames; fires OnSizeChanged where the size changed.
function M.Layout()
  for _ = 1, 8 do
    M.layoutDirty = false
    memo = {}
    for _, f in ipairs(M.frames) do
      if f:IsVisible() then
        local l, b, w, h = ComputeRect(f)
        if l then
          local r = f.__rect
          f.__rect = { l, b, w, h }
          if not r or math.abs(r[3] - w) > 0.01 or math.abs(r[4] - h) > 0.01 then
            local s = f.__scripts.OnSizeChanged
            if s then s(f, w, h) end
            for _, hk in ipairs(f.__hooks.OnSizeChanged or {}) do hk(f, w, h) end
          end
        end
      end
    end
    memo = nil
    if not M.layoutDirty then break end
  end
end

function Methods:SetSize(w, h) self.__w, self.__h = w, h; Invalidate(self) end
function Methods:SetWidth(w) self.__w = w; Invalidate(self) end
function Methods:SetHeight(h) self.__h = h; Invalidate(self) end
function Methods:GetWidth() if self.__rect then return self.__rect[3] end return self.__w or 0 end
function Methods:GetHeight() if self.__rect then return self.__rect[4] end return self.__h or 0 end
function Methods:GetSize() return self:GetWidth(), self:GetHeight() end
function Methods:GetLeft() return self.__rect and self.__rect[1] end
function Methods:GetRight() return self.__rect and (self.__rect[1] + self.__rect[3]) end
function Methods:GetBottom() return self.__rect and self.__rect[2] end
function Methods:GetTop() return self.__rect and (self.__rect[2] + self.__rect[4]) end
function Methods:GetCenter()
  local r = self.__rect
  if r then return r[1] + r[3] / 2, r[2] + r[4] / 2 end
end
function Methods:GetRect() if self.__rect then return unpack(self.__rect) end end
function Methods:GetEffectiveScale() return 1 end
function Methods:GetScale() return 1 end

-- text, visibility, scripts ------------------------------------------------------
function Methods:SetText(t) self.__text = t == nil and "" or tostring(t) end
function Methods:SetTextColor(r, g, b) self.__color = { r, g, b } end
function Methods:GetTextColor() local c = self.__color or { 1, 1, 1 }; return c[1], c[2], c[3] end
function Methods:SetAlpha(a) self.__alpha = a end
function Methods:GetAlpha() return self.__alpha or 1 end
function Methods:SetDesaturated(v) self.__desaturated = v and true or false end
function Methods:GetText() return self.__text end
function Methods:GetStringWidth() return #(self.__text or "") * 6 end
function Methods:SetFontString(fs) self.__fs = fs end
function Methods:GetFontString() return self.__fs end
function Methods:Show()
  local was = self.__shown
  self.__shown = true
  if not was then M.layoutDirty = true end
  local s = self.__scripts.OnShow
  if s then s(self) end
end
function Methods:Hide()
  local was = self.__shown
  self.__shown = false
  if was then
    local s = self.__scripts.OnHide
    if s then s(self) end
    for _, h in ipairs(self.__hooks.OnHide or {}) do h(self) end
  end
end
function Methods:SetShown(v) if v then self:Show() else self:Hide() end end
function Methods:IsShown() return self.__shown end
function Methods:IsVisible()
  local f = self
  while f do
    if not f.__shown then return false end
    f = f.__parent
  end
  return true
end
function Methods:SetChecked(v) self.__checked = v and true or false end
function Methods:GetChecked() return self.__checked end
function Methods:SetScript(name, fn) self.__scripts[name] = fn end
function Methods:GetScript(name) return self.__scripts[name] end
function Methods:HookScript(name, fn)
  self.__hooks[name] = self.__hooks[name] or {}
  table.insert(self.__hooks[name], fn)
end
function Methods:RegisterEvent(event)
  if M.unknownEvents and M.unknownEvents[event] then error("unknown event " .. event) end
  M.eventFrames[event] = M.eventFrames[event] or {}
  M.eventFrames[event][self] = true
end
function Methods:UnregisterEvent(event) if M.eventFrames[event] then M.eventFrames[event][self] = nil end end
function Methods:GetFrameLevel() return self.__level end
function Methods:SetFrameLevel(l) self.__level = l end
function Methods:GetFrameStrata() return self.__strata end
function Methods:SetFrameStrata(s) self.__strata = s end
function Methods:SetMinMaxValues(a, b) self.__min, self.__max = a, b end
function Methods:GetMinMaxValues() return self.__min, self.__max end
function Methods:SetValue(v)
  self.__value = v
  local s = self.__scripts.OnValueChanged
  if s then s(self, v) end
end
function Methods:GetValue() return self.__value end
function Methods:SetEnabled(v) self.__enabled = v end
function Methods:Enable() self.__enabled = true end
function Methods:Disable() self.__enabled = false end
function Methods:IsEnabled() return self.__enabled ~= false end

-- run a script handler plus hooks, as the client would
local function RunClick(frame, button)
  local s = frame.__scripts.OnClick
  if s then s(frame, button or "LeftButton") end
  for _, h in ipairs(frame.__hooks.OnClick or {}) do h(frame, button or "LeftButton") end
end
-- A click by the player is a hardware event. WoW's restricted calls (PlaceBid,
-- StartCommoditiesPurchase) need one: one call per click, made before the clicked button is
-- hidden or disabled. Anything else fires ADDON_ACTION_BLOCKED, as the client does.
local hw
M.blocked = {}
function M.HardwareEvent(fname)
  if hw and not hw.used and hw.frame:IsVisible() and hw.frame:IsEnabled() then
    hw.used = true
    return true
  end
  M.blocked[#M.blocked + 1] = fname
  M.FireEvent("ADDON_ACTION_BLOCKED", "HCraft", fname .. "()")
  return false
end
function M.Click(frame, button)
  local outer = hw
  hw = { frame = frame }
  RunClick(frame, button)
  hw = outer
end
function Methods:Click(button) RunClick(self, button) end -- from code: runs OnClick, but isn't a click by the player
function M.Script(frame, name, ...)
  local s = frame.__scripts[name]
  if s then s(frame, ...) end
end

function M.FireEvent(event, ...)
  local frames = M.eventFrames[event]
  if not frames then return end
  for f in pairs(frames) do
    local s = f.__scripts.OnEvent
    if s then s(f, event, ...) end
  end
end

UIParent = NewObject("Frame", "UIParent")
UIParent.__rect = { 0, 0, SCREEN_W, SCREEN_H }
Minimap = CreateFrame("Frame", "Minimap", UIParent)
Minimap:SetSize(140, 140)
Minimap:SetPoint("TOPRIGHT", UIParent, "TOPRIGHT", -20, -20)

-- tooltips -------------------------------------------------------------------------
TooltipDataProcessor = { postCalls = {} }
function TooltipDataProcessor.AddTooltipPostCall(kind, fn) table.insert(TooltipDataProcessor.postCalls, { kind = kind, fn = fn }) end

GameTooltip = NewObject("GameTooltip", "GameTooltip")
GameTooltip.lines = {}
function GameTooltip:AddLine(text) table.insert(self.lines, tostring(text)) end
function GameTooltip:AddDoubleLine(a, b) table.insert(self.lines, tostring(a) .. " | " .. tostring(b)) end
function GameTooltip:SetText(text) self.lines = { tostring(text) } end
function GameTooltip:SetOwner(owner) self.lines = {}; self.__owner = owner; self.__item = nil end
function GameTooltip:GetOwner() return self.__owner end
function GameTooltip:SetItemByID(id)
  local it = M.items[id]
  self.lines = { it and it.name or ("item " .. id) }
  self.__item = id
  for _, c in ipairs(TooltipDataProcessor.postCalls) do
    if c.kind == Enum.TooltipDataType.Item then c.fn(self, { id = id, type = c.kind }) end
  end
end
function GameTooltip:GetItem()
  local id = self.__item
  local it = id and M.items[id]
  return it and it.name, id and ("|Hitem:" .. id .. "|h[" .. (it and it.name or "?") .. "]|h"), id
end
-- what the client does when you hover an item in your bags
function M.HoverItem(itemID, owner)
  GameTooltip:SetOwner(owner or UIParent)
  GameTooltip:SetItemByID(itemID)
  return GameTooltip.lines
end

UISpecialFrames = {}
SlashCmdList = {}

C_XMLUtil = { GetTemplateInfo = function() return M.templates and {} or nil end }
function PanelTemplates_TabResize() end
function PanelTemplates_SelectTab() end
function PanelTemplates_DeselectTab() end
function PanelTemplates_SetTab(frame, id) frame.selectedTab = id end

-- errors go to the client's error handler (BugSack in game); the tests read them here
M.errors = {}
function geterrorhandler() return function(err) M.errors[#M.errors + 1] = tostring(err) end end
function debugstack() return debug.traceback("", 2) end
date = os.date
M.reloads = 0
C_UI = { Reload = function() M.reloads = M.reloads + 1 end }

---------------------------------------------------------------------------
-- game data APIs
---------------------------------------------------------------------------
Enum = { AuctionHouseSortOrder = { Price = 0 }, TooltipDataType = { Item = 0 },
  TooltipDataLineType = { None = 0, SellPrice = 11, NestedBlock = 19, ItemBinding = 20, EquipSlot = 21, ItemName = 22,
    ItemSpellTriggerLearn = 38, ErrorLine = 41, UsageRequirement = 43 } }
WOW_PROJECT_ID = 18
function GetBuildInfo() return "1.60.1", "69913", "Nov 1 2026", 16001 end
M.locale = "enUS" -- run_tests.py sets other client languages
function GetLocale() return M.locale end
M.spells = {} -- [spellID] = name, in the client's language
C_Spell = { GetSpellName = function(id) return M.spells[id] end }
NUM_BAG_SLOTS, NUM_TOTAL_EQUIPPED_BAG_SLOTS = 4, 5
for i, n in ipairs({ "Hated", "Hostile", "Unfriendly", "Neutral", "Friendly", "Honored", "Revered", "Exalted" }) do
  _G["FACTION_STANDING_LABEL" .. i] = n
end
ITEM_REQ_REPUTATION = "Requires %s - %s"
ITEM_MIN_SKILL = "Requires %s (%d)"
ITEM_SPELL_KNOWN = "Already known"

function UnitFactionGroup() return M.faction end
function UnitName(unit)
  if unit == "player" then return "Vlasky", "Horezu" end
  if unit == "npc" then return M.npc end
  return nil
end
M.realm = "" -- Forever's realmless rulesets report an empty realm
function GetRealmName() return M.realm end
function GetNormalizedRealmName() if M.realm ~= "" then return M.realm end end
function GetMoney() return M.money end
function GetRealZoneText() return M.zone end
function GetZoneText() return M.zone end
function GetQuestID() return M.questID end
function GetTitleText() return M.questTitles[M.questID] or "" end
function GetNumQuestRewards() return #M.questRewards end
function GetNumQuestChoices() return #M.questChoices end
local function QuestItems(kind) return kind == "choice" and M.questChoices or M.questRewards end
function GetQuestItemLink(kind, i) local id = QuestItems(kind)[i]; return id and ("|Hitem:" .. id .. "|h[x]|h") end
function GetQuestItemInfo(kind, i)
  local id = QuestItems(kind)[i]
  if id then return "item " .. id, 134400, 1, 3, true, id end
end
function UnitLevel(unit) if unit == "player" then return M.level end end
function GetNumLootItems() return #M.loot end
function GetLootSourceInfo(slot) return M.loot[slot] end

C_AddOns = {
  GetAddOnMetadata = function(name, key) if key == "Version" then return name == "HCraft" and "0.1.1-test" or "1.0" end end,
  GetNumAddOns = function() return 2 end,
  GetAddOnInfo = function(i) return ({ "HCraft", "Auctionator" })[i] end,
  IsAddOnLoaded = function() return true end,
}
C_DateAndTime = { GetSecondsUntilDailyReset = function() return M.resetIn end }

C_Item = {}
function C_Item.GetItemNameByID(id)
  local it = M.items[id]
  return it and it.cached and it.name or nil
end
function C_Item.GetItemInfo(id)
  local it = M.items[id]
  if it and it.cached then return it.name, "|Hitem:" .. id .. "|h[" .. it.name .. "]|h", it.quality or 1, 1, it.minLevel or 0 end
end
-- instant info from the client's item database: id, type, subtype, equip slot, icon, class, subclass
-- (by ID always; by name only for items the client has cached)
function C_Item.GetItemInfoInstant(key)
  local id = key
  if type(key) == "string" then
    id = nil
    for iid, it in pairs(M.items) do if it.cached and it.name == key then id = iid break end end
  end
  local it = id and M.items[id]
  if not it then return nil end
  return id, it.itemType or "Miscellaneous", it.subType or "Junk", it.equipLoc or "", 134400 + (id % 10), it.classID or 15, it.subClassID or 0
end
function C_Item.GetItemSpell(id)
  local it = M.items[id]
  if it and it.spellID then return it.spellName or "Learning", it.spellID end
end
function C_Item.GetItemIconByID(id) return 134400 + (id % 10) end
function C_Item.GetItemQualityByID(id) local it = M.items[id]; return it and it.quality or 1 end
function C_Item.RequestLoadItemDataByID(id)
  C_Timer.After(0.1, function()
    local it = M.items[id]
    if it then it.cached = true end
    M.FireEvent("ITEM_DATA_LOAD_RESULT", id, it ~= nil)
  end)
end
function C_Item.GetItemIDByGUID(guid) return M.guidItems[guid] end
function C_Item.GetItemCount(id, includeBank)
  local n = 0
  for _, bag in pairs(M.bags) do
    for _, s in pairs(bag) do if s.itemID == id then n = n + (s.count or 1) end end
  end
  if includeBank then n = n + (M.bank[id] or 0) end
  return n
end

-- helper for tests: put items in a bag (items must be known in M.items)
function M.SetBag(bag, slots) M.bags[bag] = slots end
function M.AddItem(id, name, cached) M.items[id] = { name = name, cached = cached ~= false } end

C_Container = {}
function C_Container.GetContainerNumSlots(bag) return M.bags[bag] and 16 or 0 end
function C_Container.GetContainerItemInfo(bag, slot)
  local s = M.bags[bag] and M.bags[bag][slot]
  if not s then return nil end
  local it = M.items[s.itemID]
  return { itemID = s.itemID, stackCount = s.count or 1, hyperlink = it and ("|Hitem:" .. s.itemID .. "|h[" .. it.name .. "]|h") }
end
function C_Container.GetContainerItemQuestInfo(bag, slot)
  local s = M.bags[bag] and M.bags[bag][slot]
  return { isQuestItem = s and s.questID ~= nil, questID = s and s.questID, isActive = false }
end

C_TooltipInfo = {}
function C_TooltipInfo.GetBagItem(bag, slot)
  local s = M.bags[bag] and M.bags[bag][slot]
  local lines = {}
  for _, l in ipairs((s and s.tooltip) or {}) do lines[#lines + 1] = { leftText = l } end
  return { lines = lines }
end
local function Lines(list)
  local lines = {}
  for _, l in ipairs(list or {}) do
    if type(l) == "table" then lines[#lines + 1] = l else lines[#lines + 1] = { leftText = l } end
  end
  return lines
end
function C_TooltipInfo.GetItemByID(id)
  local it = M.items[id]
  local lines = Lines(it and it.tooltip)
  if M.knownRecipes and M.knownRecipes[id] then table.insert(lines, 1, { leftText = "Already known" }) end
  M.tooltipReads = (M.tooltipReads or 0) + 1
  return { lines = lines, id = id }
end
function C_TooltipInfo.GetMerchantItem(i)
  return { lines = Lines(M.merchant[i] and M.merchant[i].tooltip) }
end

-- profession window: M.tradeRecipes[recipeID] = { name, learned }, M.schematics[spellID] =
-- { name, outputItemID, quantityMin, reagents = { {itemID, n} }, recipeType }
M.tradeRecipes = {}
M.schematics = {}
M.tradeProfession = nil
C_TradeSkillUI = {}
function C_TradeSkillUI.IsTradeSkillReady() return true end
function C_TradeSkillUI.IsTradeSkillLinked() return M.tradeLinked or false end
function C_TradeSkillUI.IsTradeSkillGuild() return false end
function C_TradeSkillUI.IsNPCCrafting() return false end
function C_TradeSkillUI.GetBaseProfessionInfo() return { professionName = M.tradeProfession or "" } end
function C_TradeSkillUI.GetAllRecipeIDs()
  local ids = {}
  for id in pairs(M.tradeRecipes) do ids[#ids + 1] = id end
  table.sort(ids)
  return ids
end
function C_TradeSkillUI.GetRecipeInfo(id)
  local r = M.tradeRecipes[id]
  return r and { recipeID = id, name = r.name, learned = r.learned or false }
end
function C_TradeSkillUI.GetRecipeSchematic(spellID, isRecraft)
  local s = M.schematics[spellID]
  if not s then return { recipeID = spellID, name = "", reagentSlotSchematics = {}, quantityMin = 1, quantityMax = 1 } end
  local slots = {}
  for i, r in ipairs(s.reagents or {}) do
    slots[i] = { reagents = { { itemID = r[1] } }, reagentType = 1, quantityRequired = r[2], required = true }
  end
  return { recipeID = spellID, name = s.name, outputItemID = s.outputItemID, quantityMin = s.quantityMin or 1,
           quantityMax = s.quantityMin or 1, reagentSlotSchematics = slots, recipeType = s.recipeType or 1 }
end

C_QuestLog = {}
-- { {questID = n, mapID = n, title, rewards = {itemID}, choices = {itemID}, objectives = {{numFulfilled, numRequired}}, ready} }
M.questLog = {}
function C_QuestLog.GetNumQuestLogEntries() return #M.questLog end
function C_QuestLog.GetInfo(i) local q = M.questLog[i]; return q and { questID = q.questID, title = q.title, isHeader = false } end
local function LogQuest(questID)
  for i, q in ipairs(M.questLog) do if q.questID == questID then return q, i end end
end
function C_QuestLog.GetLogIndexForQuestID(questID) local _, i = LogQuest(questID); return i end
function C_QuestLog.ReadyForTurnIn(questID) local q = LogQuest(questID); return q and q.ready or false end
function C_QuestLog.GetQuestObjectives(questID)
  local q = LogQuest(questID)
  local out = {}
  for i, o in ipairs(q and q.objectives or {}) do
    out[i] = { text = "", type = "object", finished = o[1] >= o[2], numFulfilled = o[1], numRequired = o[2] }
  end
  return out
end
function C_QuestLog.GetAllCompletedQuestIDs()
  local ids = {}
  for id, done in pairs(M.completed) do if done then ids[#ids + 1] = id end end
  table.sort(ids)
  return ids
end
function GetNumQuestLogRewards(questID) local q = LogQuest(questID); return q and q.rewards and #q.rewards or 0 end
function GetQuestLogRewardInfo(i, questID)
  local q = LogQuest(questID); local id = q and q.rewards and q.rewards[i]
  if id then return "item " .. id, 134400, 1, 3, true, id end
end
function GetNumQuestLogChoices(questID) local q = LogQuest(questID); return q and q.choices and #q.choices or 0 end
function GetQuestLogChoiceInfo(i, questID)
  local q = LogQuest(questID); local id = q and q.choices and q.choices[i]
  if id then return "item " .. id, 134400, 1, 3, true, id end
end
function C_QuestLog.GetNextWaypoint(questID)
  for _, q in ipairs(M.questLog) do if q.questID == questID then return q.mapID, 0.5, 0.5 end end
end
-- maps: [uiMapID] = name (a zone map) or { name, mapType, parent }; where the player stands:
-- M.playerMap (the most specific map) and M.playerPos[uiMapID] = { x, y } on each map around them
M.maps = { [1434] = "Stranglethorn Vale" }
M.playerMap = nil
M.playerPos = {}
M.waypoint = nil -- the map pin set with C_Map.SetUserWaypoint: { uiMapID, position = { x, y } }
M.supertracked = false
local function MapEntry(id)
  local m = M.maps[id]
  if type(m) == "string" then return { name = m, mapType = 3 } end
  return m
end
C_Map = C_Map or {}
function C_Map.GetMapInfo(id)
  local m = MapEntry(id)
  return m and { mapID = id, name = m.name, mapType = m.mapType or 3, parentMapID = m.parent or 0 } or nil
end
function C_Map.GetBestMapForUnit(unit) return unit == "player" and M.playerMap or nil end
function C_Map.GetPlayerMapPosition(id, unit)
  local pos = unit == "player" and M.playerPos[id]
  if not pos then return nil end
  return { GetXY = function() return pos[1], pos[2] end }
end
function C_Map.GetMapChildrenInfo(id, mapType)
  local out = {}
  for mid in pairs(M.maps) do
    local m = MapEntry(mid)
    if m.parent == id and (not mapType or (m.mapType or 3) == mapType) then
      out[#out + 1] = { mapID = mid, name = m.name, mapType = m.mapType or 3, parentMapID = id }
    end
  end
  return out
end
function C_Map.CanSetUserWaypointOnMap(id) return not (M.noPins and M.noPins[id]) end
function C_Map.SetUserWaypoint(point) M.waypoint = point end
UiMapPoint = { CreateFromCoordinates = function(id, x, y) return { uiMapID = id, position = { x = x, y = y } } end }
C_SuperTrack = { SetSuperTrackedUserWaypoint = function(on) M.supertracked = on end }
M.questUncached = {} -- titles the client has to ask the server for
function C_QuestLog.IsQuestFlaggedCompleted(q) return M.completed[q] or false end
function C_QuestLog.GetTitleForQuestID(q)
  if M.questUncached[q] then return nil end
  return M.questTitles[q]
end
function C_QuestLog.RequestLoadQuestByID(q)
  M.questRequests = (M.questRequests or 0) + 1
  C_Timer.After(0.2, function()
    M.questUncached[q] = nil
    M.FireEvent("QUEST_DATA_LOAD_RESULT", q, M.questTitles[q] ~= nil)
  end)
end

C_Reputation = {}
function C_Reputation.GetFactionDataByID(id) return M.factions[id] end
function C_Reputation.GetNumFactions() return 0 end
function C_Reputation.GetFactionDataByIndex() return nil end

-- Merchant's Favor changes as in game: the amount goes up, then CURRENCY_DISPLAY_UPDATE
function M.GainFavor(amount)
  M.favor = M.favor + amount
  M.FireEvent("CURRENCY_DISPLAY_UPDATE", 3402, M.favor, amount)
end
C_CurrencyInfo = {}
function C_CurrencyInfo.GetCurrencyInfo(id)
  if id == 3402 then return { name = "Merchant's Favor", quantity = M.favor, iconFileID = 1 } end
end

-- merchant
function GetMerchantNumItems() return #M.merchant end
C_MerchantFrame = {}
function C_MerchantFrame.GetItemInfo(i)
  local m = M.merchant[i]
  return m and { name = m.name, isPurchasable = true, isUsable = m.usable ~= false, spellID = m.spellID }
end
function GetMerchantItemLink(i) local m = M.merchant[i]; return m and ("|Hitem:" .. m.itemID .. "|h[" .. m.name .. "]|h") end
function GetMerchantItemCostInfo(i) return M.merchant[i] and 1 or 0 end
function GetMerchantItemCostItem(i) local m = M.merchant[i]; return 1, m.cost, "|Hcurrency:3402|h[Merchant's Favor]|h", "Merchant's Favor" end

-- auction house
C_AuctionHouse = {}
-- Blizzard's full scan: one per 15 minutes for the whole account (any addon or character); a call
-- before then gets no answer at all
M.replicateNextAt = 0
function C_AuctionHouse.ReplicateItems()
  M.replicateRequests = M.replicateRequests + 1
  if M.serverTime < M.replicateNextAt then return end
  M.replicateNextAt = M.serverTime + 15 * 60
  C_Timer.After(1, function() M.FireEvent("REPLICATE_ITEM_LIST_UPDATE") end)
end
function C_AuctionHouse.GetNumReplicateItems() return #M.auctions end
function C_AuctionHouse.GetReplicateItemInfo(i)
  local a = M.auctions[i + 1]
  if not a then return nil end
  local name = a.hasAll ~= false and a.name or nil
  return name, nil, a.count, 1, true, 1, 0, 0, 0, a.buyout, 0, false, nil, nil, nil, 0, a.itemID, a.hasAll ~= false
end
function C_AuctionHouse.MakeItemKey(id, level, suffix) return { itemID = id, itemLevel = level or 0, itemSuffix = suffix or 0 } end
-- results for one suffix of random-suffix gear: M.searchResults["<itemID>:<suffix>"]
local function Results(key)
  local sfx = key.itemSuffix or 0
  if sfx ~= 0 then return M.searchResults[key.itemID .. ":" .. sfx] end
  return M.searchResults[key.itemID]
end
-- name searches: M.browse[searchString] = { { itemID, suffix, minPrice, totalQuantity }, ... }
M.browse = {}
M.sentBrowses = {}
M.browseResults = {}
function C_AuctionHouse.SendBrowseQuery(query)
  M.sentBrowses[#M.sentBrowses + 1] = query.searchString
  C_Timer.After(0.3, function()
    M.browseResults = {}
    for _, r in ipairs(M.browse[query.searchString] or {}) do
      M.browseResults[#M.browseResults + 1] = { itemKey = { itemID = r[1], itemLevel = 0, itemSuffix = r[2] or 0 }, minPrice = r[3], totalQuantity = r[4] or 1, containsOwnerItem = false }
    end
    M.FireEvent("AUCTION_HOUSE_BROWSE_RESULTS_UPDATED")
  end)
end
function C_AuctionHouse.GetBrowseResults() return M.browseResults end
function C_AuctionHouse.HasFullBrowseResults() return true end
function C_AuctionHouse.RequestMoreBrowseResults() end
function C_AuctionHouse.IsThrottledMessageSystemReady() return not M.throttleBusy end -- M.throttleBusy: another query in flight
function C_AuctionHouse.SendSearchQuery(key)
  M.sentSearches[#M.sentSearches + 1] = key.itemID
  local r = Results(key)
  if r == false then return end -- no answer at all: the addon must time out and retry
  if r == nil then -- nothing listed: the AH answers with no results
    r = { commodity = not (M.items[key.itemID] and M.items[key.itemID].gear), list = {} }
    if (key.itemSuffix or 0) == 0 then M.searchResults[key.itemID] = r end
  end
  C_Timer.After(0.3, function()
    if r.commodity then
      M.FireEvent("COMMODITY_SEARCH_RESULTS_UPDATED", key.itemID)
    else
      M.FireEvent("ITEM_SEARCH_RESULTS_UPDATED", { itemID = key.itemID, itemLevel = 0, itemSuffix = key.itemSuffix or 0 })
    end
  end)
end
function C_AuctionHouse.GetNumCommoditySearchResults(id) local r = M.searchResults[id]; return r and #r.list or 0 end
function C_AuctionHouse.GetCommoditySearchResultInfo(id, i)
  local e = M.searchResults[id].list[i]
  return { unitPrice = e[1], quantity = e[2] }
end
function C_AuctionHouse.HasFullCommoditySearchResults() return true end
function C_AuctionHouse.GetCommoditySearchResultsQuantity(id)
  local n = 0
  for _, e in ipairs(M.searchResults[id].list) do n = n + e[2] end
  return n
end
function C_AuctionHouse.GetNumItemSearchResults(key) local r = Results(key); return r and #r.list or 0 end
-- Item rows as Forever sends them: identical one-item auctions grouped, { price each, how many }.
-- PlaceBid on a row's auctionID buys one of them.
local function AuctionID(key, i) return key.itemID * 10 + i + (key.itemSuffix or 0) * 1000 end
function C_AuctionHouse.GetItemSearchResultInfo(key, i)
  local e = Results(key).list[i]
  return { buyoutAmount = e[1], quantity = e[2], auctionID = AuctionID(key, i), containsOwnerItem = false }
end

-- purchases: every call is recorded; the AH answers a moment later
M.purchases = {}
M.quoteFactor = 1
function C_AuctionHouse.StartCommoditiesPurchase(itemID, qty, unit)
  if not M.HardwareEvent("StartCommoditiesPurchase") then return end
  table.insert(M.purchases, { "start", itemID, qty, unit })
  local r = M.searchResults[itemID]
  C_Timer.After(0.2, function()
    if not r or not r.commodity then M.FireEvent("COMMODITY_PRICE_UNAVAILABLE") return end
    local left, total = qty, 0
    for _, e in ipairs(r.list) do
      local take = math.min(left, e[2])
      total, left = total + take * e[1], left - take
    end
    if left > 0 then M.FireEvent("COMMODITY_PRICE_UNAVAILABLE") return end
    total = math.floor(total * M.quoteFactor)
    M.FireEvent("COMMODITY_PRICE_UPDATED", math.ceil(total / qty), total)
  end)
end
function C_AuctionHouse.ConfirmCommoditiesPurchase(itemID, qty) -- no click needed (not restricted)
  table.insert(M.purchases, { "confirm", itemID, qty })
  local r, left = M.searchResults[itemID], qty
  for _, e in ipairs(r and r.list or {}) do -- the cheapest units are gone
    local take = math.min(left, e[2])
    e[2], left = e[2] - take, left - take
  end
  if r then
    for i = #r.list, 1, -1 do if r.list[i][2] <= 0 then table.remove(r.list, i) end end
  end
  C_Timer.After(0.2, function() M.FireEvent("COMMODITY_PURCHASE_SUCCEEDED") end)
end
function C_AuctionHouse.CancelCommoditiesPurchase() table.insert(M.purchases, { "cancel" }) end
function C_AuctionHouse.PlaceBid(auctionID, amount)
  if not M.HardwareEvent("PlaceBid") then return end
  table.insert(M.purchases, { "bid", auctionID, amount })
  for id, r in pairs(M.searchResults) do -- one auction of that row is gone
    local itemID, suffix = tostring(id):match("^(%d+):?(%d*)$")
    local key = { itemID = tonumber(itemID), itemSuffix = tonumber(suffix) or 0 }
    for i, e in ipairs(type(r) == "table" and not r.commodity and r.list or {}) do
      if AuctionID(key, i) == auctionID then
        e[2] = e[2] - 1
        if e[2] <= 0 then table.remove(r.list, i) end
        break
      end
    end
  end
  C_Timer.After(0.2, function() M.FireEvent("AUCTION_HOUSE_PURCHASE_COMPLETED", auctionID) end)
end
function issecurevariable() return true end
function M.CountPurchases(kind)
  local n = 0
  for _, pch in ipairs(M.purchases) do if pch[1] == kind then n = n + 1 end end
  return n
end
function C_AuctionHouse.HasFullItemSearchResults() return true end
