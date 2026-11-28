-- Supply-faction reputation (ACA for Alliance, DSL for Horde) and Merchant's Favor.
local _, ns = ...
local L = ns.L
local U = ns.U

local Rep = {}
ns.Reputation = Rep

local factionID       -- found on this client
local lastStanding    -- absolute standing value last time we looked

function Rep:GetFactionInfo()
  local side = U.PlayerSide()
  return side and ns.Data.Factions[side] or nil, side
end

local function ReadByID(id)
  if not id then return nil end
  if C_Reputation and C_Reputation.GetFactionDataByID then
    local d = C_Reputation.GetFactionDataByID(id)
    if d and d.name then
      return {
        id = id, name = d.name, reaction = d.reaction,
        min = d.currentReactionThreshold or 0, max = d.nextReactionThreshold or 0,
        value = d.currentStanding or 0,
      }
    end
  elseif GetFactionInfoByID then
    local name, _, standingID, barMin, barMax, barValue = GetFactionInfoByID(id)
    if name then
      return { id = id, name = name, reaction = standingID, min = barMin or 0, max = barMax or 0, value = barValue or 0 }
    end
  end
  return nil
end

-- Find this client's faction ID: saved, known guesses, the reputation list, then an ID sweep.
local function FindFactionID()
  local info, side = Rep:GetFactionInfo()
  if not info then return nil end
  -- The name check needs an English client; other languages trust the known IDs.
  local function Match(d) return d ~= nil and (not ns.isEnglish or d.name == info.name) end
  local saved = ns.db.factionIDs[side]
  local d = ReadByID(saved)
  if Match(d) then return saved end
  for _, id in ipairs(info.factionIDs) do
    d = ReadByID(id)
    if Match(d) then return id end
  end
  if not ns.isEnglish then return nil end
  if C_Reputation and C_Reputation.GetNumFactions and C_Reputation.GetFactionDataByIndex then
    for i = 1, C_Reputation.GetNumFactions() do
      local fd = C_Reputation.GetFactionDataByIndex(i)
      if fd and fd.name == info.name and fd.factionID then return fd.factionID end
    end
  end
  for id = 2000, 3600 do
    d = ReadByID(id)
    if d and d.name == info.name then return id end
  end
  return nil
end

local lastSearch -- don't sweep faction IDs more than once a minute
function Rep:Refresh()
  if not ns.db then return end
  local _, side = self:GetFactionInfo()
  if not side then return end
  if not factionID and (not lastSearch or GetTime() - lastSearch > 60) then
    lastSearch = GetTime()
    factionID = FindFactionID()
    if factionID then ns.db.factionIDs[side] = factionID end
  end
end

-- Returns { name, reaction, standing ("Friendly"), value, min, max, cur (into rank), need (rank size) } or nil
function Rep:Get()
  local info = self:GetFactionInfo()
  if not info then return nil end
  self:Refresh()
  local d = ReadByID(factionID)
  if not d then return nil end
  d.standing = _G["FACTION_STANDING_LABEL" .. tostring(d.reaction)] or ns.Data.STANDINGS[d.reaction] or "?"
  d.cur = (d.value or 0) - (d.min or 0)
  d.need = (d.max or 0) - (d.min or 0)
  d.factionName = ns.isEnglish and info.name or d.name -- the client's own name on other languages
  return d
end

-- The supply faction's name in the client's language (the built-in English name until it's found).
function Rep:FactionName()
  local info = self:GetFactionInfo()
  local d = info and self:Get()
  return (d and d.factionName) or (info and info.name) or nil
end

-- Standing index (1 Hated .. 8 Exalted); Neutral if the faction isn't found yet.
function Rep:GetReaction()
  local d = self:Get()
  return d and d.reaction or ns.Data.STANDING_INDEX.Neutral
end

function Rep:MeetsStanding(standingName)
  local needed = ns.Data.STANDING_INDEX[standingName or "Neutral"] or 4
  return self:GetReaction() >= needed
end

function Rep:GetAbsolute()
  local d = self:Get()
  return d and d.value or nil
end

---------------------------------------------------------------------------
-- Today's reputation gains (locale-independent: standing deltas on UPDATE_FACTION)
---------------------------------------------------------------------------
local function TrimLog()
  local log = ns.char.repLog
  local reset = U.LastDailyReset()
  for i = #log, 1, -1 do
    if (log[i].t or 0) < reset then table.remove(log, i) end
  end
end

function Rep:GainedToday()
  if not ns.char then return 0 end
  TrimLog()
  local total = 0
  for _, entry in ipairs(ns.char.repLog) do total = total + (entry.amount or 0) end
  return total
end

local function OnFactionUpdate()
  if not ns.db then return end
  local value = Rep:GetAbsolute()
  if value and lastStanding and value > lastStanding then
    local log = ns.char.repLog
    log[#log + 1] = { t = U.Now(), amount = value - lastStanding }
    TrimLog()
    ns:Fire("REPUTATION_GAINED", value - lastStanding)
  end
  if value then lastStanding = value end
  ns:Fire("REPUTATION_UPDATED")
end

ns:Subscribe("LOGIN", function()
  Rep:Refresh()
  lastStanding = Rep:GetAbsolute()
end)
ns:On("UPDATE_FACTION", OnFactionUpdate)

---------------------------------------------------------------------------
-- Merchant's Favor
---------------------------------------------------------------------------
function Rep:GetFavor()
  if not (C_CurrencyInfo and C_CurrencyInfo.GetCurrencyInfo) then return nil end
  local info = C_CurrencyInfo.GetCurrencyInfo(ns.Data.MERCHANTS_FAVOR_CURRENCY)
  if info and info.name and info.name ~= "" then
    return info.quantity or 0, info.iconFileID, info.name
  end
  return nil
end

-- The currency's name in the client's language.
function Rep:FavorName()
  local _, _, name = self:GetFavor()
  return name or L["Merchant's Favor"]
end

ns:On("CURRENCY_DISPLAY_UPDATE", function() ns:Fire("FAVOR_UPDATED") end)

ns:AddCommand("rep", L["print supply-faction standing"], function()
  local d = Rep:Get()
  if not d then
    ns:Print(L["supply faction not found on this character yet."])
    return
  end
  ns:Print((L["%s: %s %s / %s (faction ID %s)"]):format(d.factionName, d.standing, U.Commas(d.cur), U.Commas(d.need), tostring(d.id)))
end)

ns:AddDiagnostic("reputation", function()
  local info = Rep:GetFactionInfo()
  local d = Rep:Get()
  local ids = {}
  for side, id in pairs(ns.db.factionIDs) do ids[#ids + 1] = side .. "=" .. tostring(id) end
  ns:Log("I", ("supply faction: %s | saved faction IDs: %s | %s"):format(
    info and (info.side .. ", " .. info.name) or "none (no side chosen yet)",
    #ids > 0 and table.concat(ids, ", ") or "none",
    d and ("%s %s / %s, faction ID %s"):format(d.standing, U.Commas(d.cur), U.Commas(d.need), tostring(d.id)) or "standing not found"))
  ns:Log("I", ("Merchant's Favor: %s | reputation gained today: %s"):format(tostring(Rep:GetFavor()), tostring(Rep:GainedToday())))
end)
