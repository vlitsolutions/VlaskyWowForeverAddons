-- Minimal World of Warcraft API mock so the addon's logic and UI code can run outside the game.
-- It is permissive: unknown frame methods (PascalCase) are no-ops, unknown fields are nil.
local M = {}
__mock = M

M.serverTime = 1795700000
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
function GetCursorPosition() return 100, 100 end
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
  end
  M.serverTime = M.serverTime + math.floor(target - M.gameTime)
  M.gameTime = target
end

---------------------------------------------------------------------------
-- frames
---------------------------------------------------------------------------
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

local function NewObject(kind, name, parent)
  local o = setmetatable({ __kind = kind, __name = name, __parent = parent, __scripts = {}, __hooks = {},
    __shown = true, __text = "", __w = nil, __h = nil, __level = 1, __value = 0, __min = 0, __max = 0 }, FrameMT)
  if name then _G[name] = o end
  return o
end
M.NewObject = NewObject

function CreateFrame(kind, name, parent, template)
  local f = NewObject(kind or "Frame", name, parent)
  f.__template = template
  M.frames = M.frames or {}
  M.frames[#M.frames + 1] = f
  return f
end

function Methods:CreateTexture(name) return NewObject("Texture", name, self) end
function Methods:CreateFontString(name) return NewObject("FontString", name, self) end
function Methods:CreateAnimationGroup() return NewObject("AnimationGroup", nil, self) end
function Methods:GetThumbTexture() self.__thumb = self.__thumb or NewObject("Texture", nil, self); return self.__thumb end
function Methods:GetParent() return self.__parent end
function Methods:GetName() return self.__name end
function Methods:SetSize(w, h) self.__w, self.__h = w, h end
function Methods:SetWidth(w) self.__w = w end
function Methods:SetHeight(h) self.__h = h end
function Methods:GetWidth() return self.__w or 800 end
function Methods:GetHeight() return self.__h or 400 end
function Methods:GetSize() return self:GetWidth(), self:GetHeight() end
function Methods:SetText(t) self.__text = t == nil and "" or tostring(t) end
function Methods:GetText() return self.__text end
function Methods:GetStringWidth() return #(self.__text or "") * 6 end
function Methods:Show() self.__shown = true; local s = self.__scripts.OnShow; if s then s(self) end end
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
function Methods:IsVisible() return self.__shown end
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
function Methods:GetPoint() return "CENTER", nil, "CENTER", 0, 0 end
function Methods:GetCenter() return 0, 0 end
function Methods:GetEffectiveScale() return 1 end
function Methods:SetMinMaxValues(a, b) self.__min, self.__max = a, b end
function Methods:GetMinMaxValues() return self.__min, self.__max end
function Methods:SetValue(v)
  self.__value = v
  local s = self.__scripts.OnValueChanged
  if s then s(self, v) end
end
function Methods:GetValue() return self.__value end
function Methods:SetFontString(fs) self.__fs = fs end
function Methods:SetEnabled(v) self.__enabled = v end

-- run a script handler plus hooks, as the client would
function M.Click(frame, button)
  local s = frame.__scripts.OnClick
  if s then s(frame, button or "LeftButton") end
  for _, h in ipairs(frame.__hooks.OnClick or {}) do h(frame, button or "LeftButton") end
end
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
Minimap = NewObject("Frame", "Minimap")
GameTooltip = NewObject("GameTooltip", "GameTooltip")
GameTooltip.lines = {}
function GameTooltip:AddLine(text) table.insert(self.lines, tostring(text)) end
function GameTooltip:AddDoubleLine(a, b) table.insert(self.lines, tostring(a) .. " | " .. tostring(b)) end
function GameTooltip:SetText(text) self.lines = { tostring(text) } end
function GameTooltip:SetOwner() self.lines = {} end
UISpecialFrames = {}
SlashCmdList = {}

C_XMLUtil = { GetTemplateInfo = function() return M.templates and {} or nil end }
function PanelTemplates_TabResize() end
function PanelTemplates_SelectTab() end
function PanelTemplates_DeselectTab() end

---------------------------------------------------------------------------
-- game data APIs
---------------------------------------------------------------------------
Enum = { AuctionHouseSortOrder = { Price = 0 } }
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
function GetRealmName() return "Normal" end
function GetNormalizedRealmName() return "Normal" end
function GetMoney() return M.money end
function GetRealZoneText() return M.zone end
function GetZoneText() return M.zone end
function GetQuestID() return M.questID end
function GetNumQuestRewards() return #M.questRewards end
function GetQuestItemLink(_, i) local id = M.questRewards[i]; return id and ("|Hitem:" .. id .. "|h[x]|h") end
function GetNumLootItems() return #M.loot end
function GetLootSourceInfo(slot) return M.loot[slot] end

C_AddOns = { GetAddOnMetadata = function() return "0.1.0-test" end }
C_DateAndTime = { GetSecondsUntilDailyReset = function() return M.resetIn end }

C_Item = {}
function C_Item.GetItemNameByID(id)
  local it = M.items[id]
  return it and it.cached and it.name or nil
end
function C_Item.GetItemInfo(id)
  local it = M.items[id]
  if it and it.cached then return it.name, "|Hitem:" .. id .. "|h[" .. it.name .. "]|h", 1 end
end
function C_Item.GetItemIconByID(id) return 134400 + (id % 10) end
function C_Item.GetItemQualityByID() return 1 end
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
function C_TooltipInfo.GetItemByID(id)
  local lines = {}
  if M.knownRecipes and M.knownRecipes[id] then lines[1] = { leftText = "Already known" } end
  return { lines = lines }
end
function C_TooltipInfo.GetMerchantItem(i)
  local lines = {}
  for _, l in ipairs(M.merchant[i] and M.merchant[i].tooltip or {}) do lines[#lines + 1] = { leftText = l } end
  return { lines = lines }
end

C_QuestLog = {}
function C_QuestLog.IsQuestFlaggedCompleted(q) return M.completed[q] or false end
function C_QuestLog.GetTitleForQuestID(q) return M.questTitles[q] end

C_Reputation = {}
function C_Reputation.GetFactionDataByID(id) return M.factions[id] end
function C_Reputation.GetNumFactions() return 0 end
function C_Reputation.GetFactionDataByIndex() return nil end

C_CurrencyInfo = {}
function C_CurrencyInfo.GetCurrencyInfo(id)
  if id == 3402 then return { name = "Merchant's Favor", quantity = M.favor, iconFileID = 1 } end
end

-- merchant
function GetMerchantNumItems() return #M.merchant end
C_MerchantFrame = {}
function C_MerchantFrame.GetItemInfo(i)
  local m = M.merchant[i]
  return m and { name = m.name, isPurchasable = true }
end
function GetMerchantItemLink(i) local m = M.merchant[i]; return m and ("|Hitem:" .. m.itemID .. "|h[" .. m.name .. "]|h") end
function GetMerchantItemCostInfo(i) return M.merchant[i] and 1 or 0 end
function GetMerchantItemCostItem(i) local m = M.merchant[i]; return 1, m.cost, "|Hcurrency:3402|h[Merchant's Favor]|h", "Merchant's Favor" end

-- auction house
C_AuctionHouse = {}
function C_AuctionHouse.ReplicateItems()
  M.replicateRequests = M.replicateRequests + 1
  C_Timer.After(1, function() M.FireEvent("REPLICATE_ITEM_LIST_UPDATE") end)
end
function C_AuctionHouse.GetNumReplicateItems() return #M.auctions end
function C_AuctionHouse.GetReplicateItemInfo(i)
  local a = M.auctions[i + 1]
  if not a then return nil end
  local name = a.hasAll ~= false and a.name or nil
  return name, nil, a.count, 1, true, 1, 0, 0, 0, a.buyout, 0, false, nil, nil, nil, 0, a.itemID, a.hasAll ~= false
end
function C_AuctionHouse.MakeItemKey(id) return { itemID = id } end
function C_AuctionHouse.IsThrottledMessageSystemReady() return true end
function C_AuctionHouse.SendSearchQuery(key)
  M.sentSearches[#M.sentSearches + 1] = key.itemID
  local r = M.searchResults[key.itemID]
  if r == false or r == nil then return end -- no answer: the addon must time out and retry
  C_Timer.After(0.3, function()
    if r.commodity then
      M.FireEvent("COMMODITY_SEARCH_RESULTS_UPDATED", key.itemID)
    else
      M.FireEvent("ITEM_SEARCH_RESULTS_UPDATED", { itemID = key.itemID })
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
function C_AuctionHouse.GetNumItemSearchResults(key) local r = M.searchResults[key.itemID]; return r and #r.list or 0 end
function C_AuctionHouse.GetItemSearchResultInfo(key, i)
  local e = M.searchResults[key.itemID].list[i]
  return { buyoutAmount = e[1], quantity = e[2] }
end
function C_AuctionHouse.HasFullItemSearchResults() return true end
