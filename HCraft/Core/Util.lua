-- Shared helpers: money, colours, time, daily reset, player side, item info.
local _, ns = ...
local L = ns.L

local U = {}
ns.U = U

---------------------------------------------------------------------------
-- Colours (hex without the |cff prefix)
---------------------------------------------------------------------------
U.COLOR = {
  gold = "ffd100",
  white = "ffffff",
  gray = "9d9d9d",
  dim = "7f7f7f",
  green = "40ff40",
  yellow = "ffd640",
  red = "ff5050",
  blue = "4aa3ff",
  orange = "ff9933",
  alliance = "4a90ff",
  horde = "ff4040",
}

function U.Color(hex, text)
  return "|cff" .. hex .. tostring(text) .. "|r"
end

U.TIER_COLOR = { J = "1eff00", E = "0070dd", A = "a335ee" }
U.TIER_NAME = { J = L["Journeyman"], E = L["Expert"], A = L["Artisan"] }
U.TIER_ORDER = { J = 1, E = 2, A = 3 }

U.ICON_CHECK = "|TInterface\\RaidFrame\\ReadyCheck-Ready:14:14|t"
U.ICON_CROSS = "|TInterface\\RaidFrame\\ReadyCheck-NotReady:14:14|t"
U.ICON_WAIT = "|TInterface\\RaidFrame\\ReadyCheck-Waiting:14:14|t"

---------------------------------------------------------------------------
-- Money
---------------------------------------------------------------------------
local GOLD_ICON = "|TInterface\\MoneyFrame\\UI-GoldIcon:12:12:2:0|t"
local SILVER_ICON = "|TInterface\\MoneyFrame\\UI-SilverIcon:12:12:2:0|t"
local COPPER_ICON = "|TInterface\\MoneyFrame\\UI-CopperIcon:12:12:2:0|t"

-- Coin text with gold/silver/copper icons, e.g. "12[g] 34[s]". plain = true gives "12g 34s".
-- Rounds away copper above 1 gold.
function U.Money(copper, plain)
  local withIcons = not plain
  if not copper then return "" end
  copper = math.floor(copper + 0.5)
  local negative = copper < 0
  if negative then copper = -copper end
  local g = math.floor(copper / 10000)
  local s = math.floor((copper % 10000) / 100)
  local c = copper % 100
  local gi, si, ci = "g", "s", "c"
  if withIcons then gi, si, ci = GOLD_ICON, SILVER_ICON, COPPER_ICON end
  local text
  if g > 0 then
    text = s > 0 and ("%d%s %d%s"):format(g, gi, s, si) or ("%d%s"):format(g, gi)
  elseif s > 0 then
    text = c > 0 and ("%d%s %d%s"):format(s, si, c, ci) or ("%d%s"):format(s, si)
  else
    text = ("%d%s"):format(c, ci)
  end
  return negative and ("-" .. text) or text
end

U.MONEY_ICON = { g = GOLD_ICON, s = SILVER_ICON, c = COPPER_ICON }

-- The parts U.Money shows: gold, silver, copper (nil = not shown), negative.
function U.MoneyParts(copper)
  copper = math.floor((copper or 0) + 0.5)
  local negative = copper < 0
  if negative then copper = -copper end
  local g = math.floor(copper / 10000)
  local s = math.floor((copper % 10000) / 100)
  local c = copper % 100
  if g > 0 then return g, (s > 0 and s or nil), nil, negative end
  if s > 0 then return nil, s, (c > 0 and c or nil), negative end
  return nil, nil, c, negative
end

-- All three parts, as Blizzard's AH shows prices: gold (nil below 1 gold), silver, copper.
function U.MoneyPartsAll(copper)
  copper = math.floor((copper or 0) + 0.5)
  local negative = copper < 0
  if negative then copper = -copper end
  local g = math.floor(copper / 10000)
  return g > 0 and g or nil, math.floor((copper % 10000) / 100), copper % 100, negative
end

-- Merchant's Favor: the currency's own icon after an amount ("45 [icon]").
local favorIcon
function U.FavorIcon(size)
  if not favorIcon and C_CurrencyInfo and C_CurrencyInfo.GetCurrencyInfo then
    local ok, info = pcall(C_CurrencyInfo.GetCurrencyInfo, ns.Data.MERCHANTS_FAVOR_CURRENCY or 3402)
    if ok and info and info.iconFileID and not U.IsSecret(info.iconFileID) then favorIcon = info.iconFileID end
  end
  size = size or 12
  return ("|T%s:%d:%d:0:0|t"):format(tostring(favorIcon or "Interface\\Icons\\INV_Misc_Coin_02"), size, size)
end

function U.Favor(amount, size)
  if amount == nil then return "" end
  return U.Commas(amount) .. " " .. U.FavorIcon(size)
end

---------------------------------------------------------------------------
-- Numbers & strings
---------------------------------------------------------------------------
function U.Commas(n)
  local s = tostring(math.floor((n or 0) + 0.5))
  local formatted = s:reverse():gsub("(%d%d%d)", "%1,"):reverse()
  return (formatted:gsub("^,", ""):gsub("^%-,", "-"))
end

function U.Trim(s)
  return (s and s:gsub("^%s+", ""):gsub("%s+$", "")) or s
end

-- Plain (non-pattern) prefix check
function U.StartsWith(s, prefix)
  return s and prefix and s:sub(1, #prefix) == prefix
end

---------------------------------------------------------------------------
-- Time
---------------------------------------------------------------------------
function U.Now()
  return (GetServerTime and GetServerTime()) or time()
end

function U.Ago(t)
  if not t then return "never" end
  local d = U.Now() - t
  if d < 0 then d = 0 end
  if d < 60 then return L["just now"] end
  if d < 3600 then return (L["%dm ago"]):format(math.floor(d / 60)) end
  if d < 86400 then return (L["%dh ago"]):format(math.floor(d / 3600)) end
  return (L["%dd ago"]):format(math.floor(d / 86400))
end

function U.Duration(seconds)
  seconds = math.max(0, math.floor(seconds or 0))
  local h = math.floor(seconds / 3600)
  local m = math.floor((seconds % 3600) / 60)
  if h > 0 then return (L["%dh %dm"]):format(h, m) end
  if m > 0 then return (L["%dm %ds"]):format(m, seconds % 60) end
  return (L["%ds"]):format(seconds)
end

function U.SecondsUntilDailyReset()
  if C_DateAndTime and C_DateAndTime.GetSecondsUntilDailyReset then
    local s = C_DateAndTime.GetSecondsUntilDailyReset()
    if s and s > 0 then return s end
  end
  if GetQuestResetTime then
    local s = GetQuestResetTime()
    if s and s > 0 then return s end
  end
  return nil
end

-- Server time of the most recent daily reset (dailies done after this count as "today").
function U.LastDailyReset()
  local untilReset = U.SecondsUntilDailyReset()
  if not untilReset then return U.Now() - 86400 end
  return U.Now() + untilReset - 86400
end

---------------------------------------------------------------------------
-- Player
---------------------------------------------------------------------------
-- "Alliance", "Horde" or nil (e.g. a Skyborne character before choosing a side)
function U.PlayerSide()
  local side = UnitFactionGroup and UnitFactionGroup("player")
  if side == "Alliance" or side == "Horde" then return side end
  return nil
end

-- Forever's realmless rulesets report an empty realm name, so fall back to "Forever".
local REALM_FALLBACK = "Forever"
function U.Realm()
  local realm = GetNormalizedRealmName and GetNormalizedRealmName()
  if not realm or realm == "" then realm = GetRealmName and GetRealmName() end
  if not realm or realm == "" then realm = REALM_FALLBACK end
  return realm
end

function U.CharacterKey()
  local name, second = UnitName("player")
  -- Forever characters have two-part names; UnitName's second return can be the second name.
  local full = second and second ~= "" and (name .. " " .. second) or name
  return (full or "?") .. "-" .. U.Realm()
end

-- Each auction house (ruleset/realm + faction) has its own prices.
function U.HouseKey()
  local side = (UnitFactionGroup and UnitFactionGroup("player")) or "?"
  return U.Realm() .. "-" .. side
end

-- 0.1.0 saved data under keys with an empty realm ("-Alliance", "Name Second-"): move it.
ns:Subscribe("DB_READY", function()
  local db = ns.db
  local function Move(map, old, new)
    if map[old] ~= nil and map[new] == nil then map[new] = map[old] end
    map[old] = nil
  end
  for _, side in ipairs({ "Alliance", "Horde", "?" }) do
    Move(db.prices, "-" .. side, REALM_FALLBACK .. "-" .. side)
    Move(db.lastFullScan, "-" .. side, REALM_FALLBACK .. "-" .. side)
  end
  local old = {}
  for key in pairs(db.recipeKnown) do
    if type(key) == "string" and key:sub(-1) == "-" then old[#old + 1] = key end
  end
  for _, key in ipairs(old) do Move(db.recipeKnown, key, key .. REALM_FALLBACK) end
end)

---------------------------------------------------------------------------
-- Items
---------------------------------------------------------------------------
local GetItemInfo = (C_Item and C_Item.GetItemInfo) or GetItemInfo
local GetItemNameByID = C_Item and C_Item.GetItemNameByID
local GetItemIconByID = (C_Item and C_Item.GetItemIconByID) or GetItemIcon
local GetItemQualityByID = C_Item and C_Item.GetItemQualityByID

function U.ItemName(itemID)
  if not itemID then return nil end
  local name = GetItemNameByID and GetItemNameByID(itemID)
  if not name and GetItemInfo then name = GetItemInfo(itemID) end
  return name
end

-- Names in the client's language. English clients keep the addon's own names (they match its
-- data); other clients get the game's name for the item or spell once the client has it.
local nameAsked = {}
function U.LocalItemName(itemID, fallback)
  if ns.isEnglish or not itemID then return fallback end
  local name = U.ItemName(itemID)
  if type(name) == "string" and name ~= "" and not U.IsSecret(name) then return name end
  if not nameAsked[itemID] and ns.Items and ns.Items.Load then -- the windows redraw once it arrives
    nameAsked[itemID] = true
    ns.Items:Load(itemID, function() ns:Fire("ITEM_NAMES_LOADED") end)
  end
  return fallback
end

function U.LocalSpellName(spellID, fallback)
  if ns.isEnglish or not spellID then return fallback end
  local name = (C_Spell and C_Spell.GetSpellName and C_Spell.GetSpellName(spellID)) or (GetSpellInfo and (GetSpellInfo(spellID)))
  if type(name) == "string" and name ~= "" and not U.IsSecret(name) then return name end
  return fallback
end

-- "Honored" -> the client's own word for that standing.
function U.StandingLabel(standing)
  local i = ns.Data.STANDING_INDEX and ns.Data.STANDING_INDEX[standing]
  local label = i and _G["FACTION_STANDING_LABEL" .. i]
  if type(label) == "string" and label ~= "" and not U.IsSecret(label) then return label end
  return L[standing or "?"]
end

function U.ItemIcon(itemID)
  if not itemID then return 134400 end -- question mark
  return (GetItemIconByID and GetItemIconByID(itemID)) or 134400
end

-- Inline icon for text: "|T<icon>:14:14|t"
function U.IconText(itemIDOrIcon, size, isIcon)
  local icon = isIcon and itemIDOrIcon or U.ItemIcon(itemIDOrIcon)
  size = size or 14
  return ("|T%s:%d:%d:0:0|t"):format(tostring(icon), size, size)
end

-- Item quality colours (hex without |cff): poor, common, uncommon, rare, epic, legendary
U.QUALITY_COLOR = { [0] = "9d9d9d", [1] = "ffffff", [2] = "1eff00", [3] = "0070dd", [4] = "a335ee", [5] = "ff8000" }

function U.ItemQuality(itemID)
  if not itemID then return nil end
  if GetItemQualityByID then return GetItemQualityByID(itemID) end
  if GetItemInfo then
    local _, _, quality = GetItemInfo(itemID)
    return quality
  end
end

function U.ItemLink(itemID)
  if not itemID or not GetItemInfo then return nil end
  local _, link = GetItemInfo(itemID)
  return link
end

function U.ItemIDFromLink(link)
  if type(link) ~= "string" then return nil end
  local id = link:match("item:(%d+)")
  return id and tonumber(id)
end

-- Ask the client to load item data; ns.Items fires "ITEM_LOADED" when it arrives.
function U.RequestItem(itemID)
  if not itemID then return end
  if C_Item and C_Item.RequestLoadItemDataByID then
    C_Item.RequestLoadItemDataByID(itemID)
  elseif GetItemInfo then
    GetItemInfo(itemID)
  end
end

function U.IsSecret(value)
  return issecretvalue ~= nil and issecretvalue(value) or false
end

---------------------------------------------------------------------------
-- Maps
---------------------------------------------------------------------------
-- A map's name in the client's language, or nil.
function U.MapName(mapID)
  if not (mapID and C_Map and C_Map.GetMapInfo) then return nil end
  local info = C_Map.GetMapInfo(mapID)
  local name = info and info.name
  if type(name) == "string" and name ~= "" and not U.IsSecret(name) then return name end
  return nil
end

-- Put the game's own map pin on a spot (x, y from 0 to 1) and track it. False if the client
-- refuses (no such map, or a map that takes no pins).
function U.SetWaypoint(mapID, x, y)
  if not (mapID and x and y and C_Map and C_Map.SetUserWaypoint and UiMapPoint and UiMapPoint.CreateFromCoordinates) then
    return false
  end
  if C_Map.CanSetUserWaypointOnMap and not C_Map.CanSetUserWaypointOnMap(mapID) then return false end
  local ok = pcall(C_Map.SetUserWaypoint, UiMapPoint.CreateFromCoordinates(mapID, x, y))
  if not ok then return false end
  if C_SuperTrack and C_SuperTrack.SetSuperTrackedUserWaypoint then pcall(C_SuperTrack.SetSuperTrackedUserWaypoint, true) end
  return true
end

---------------------------------------------------------------------------
-- Tables
---------------------------------------------------------------------------
function U.Keys(t)
  local out = {}
  for k in pairs(t) do out[#out + 1] = k end
  return out
end

function U.SortedKeys(t)
  local out = U.Keys(t)
  table.sort(out, function(a, b) return tostring(a) < tostring(b) end)
  return out
end

function U.Count(t)
  local n = 0
  for _ in pairs(t) do n = n + 1 end
  return n
end
