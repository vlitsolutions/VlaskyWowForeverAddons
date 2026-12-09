-- Craftsman's Writs: data index, completion (each order once per character since the hotfixes of
-- December 8, 2026), the one-time supply quests, and learning (quest ID, customer, zone,
-- reputation and coin) from your own turn-ins. Learned data is shared by all your characters.
local _, ns = ...
local L = ns.L
local U = ns.U

local Writs = {}
ns.Writs = Writs

local PREFIX = "Craftsman's Writ"
local list, byItem, byName, byQuest = {}, {}, {}, {}

local function WritNameFromItemName(itemName)
  return itemName and itemName:match("^Craftsman's Writ[:%-]%s*(.+)$")
end

local function Index(writ)
  byItem[writ.itemID] = writ
  if writ.name then byName[writ.name] = writ end
  if writ.questID then byQuest[writ.questID] = writ end
end

local function Learned(itemID)
  local db = ns.db.writs
  local entry = db[itemID]
  if not entry then
    entry = {}
    db[itemID] = entry
  end
  return entry
end

local function ApplyLearned(writ)
  local l = ns.db.writs[writ.itemID]
  local savedName = ns.db.writNames[writ.itemID]
  if not writ.name and savedName then writ.name = savedName end
  if l then
    writ.questID = l.questID or writ.questID
    if l.npc then writ.npc = l.npc end
    if l.zone then writ.zone = l.zone end
    if not writ.tier and l.tier then writ.tier = l.tier end
    if not writ.prof and l.prof then writ.prof = l.prof end
  end
end

-- Quest ID from the writ's item ID (see Data/Writs.lua); confirmed by title in VerifyQuestIDs.
local function DerivedQuestID(itemID)
  local D = ns.Data
  if D.WRIT_QUEST_IDS and D.WRIT_QUEST_IDS[itemID] then return D.WRIT_QUEST_IDS[itemID] end
  if D.WRIT_QUEST_OFFSET and itemID >= D.WRIT_ITEM_FIRST and itemID <= D.WRIT_ITEM_LAST then
    return itemID - D.WRIT_QUEST_OFFSET
  end
end

function Writs:Build()
  wipe(list); wipe(byItem); wipe(byName); wipe(byQuest)
  for _, data in ipairs(ns.Data.Writs) do
    local writ = {}
    for k, v in pairs(data) do writ[k] = v end
    writ.seedZone = data.zone -- the zone the built-in coordinates belong to
    ApplyLearned(writ)
    if not writ.questID then
      local questID = DerivedQuestID(writ.itemID)
      if questID then writ.questID, writ.questDerived = questID, true end
    end
    list[#list + 1] = writ
    Index(writ)
    ns.Items:TrackWritItem(writ)
  end
  -- Writs seen in game that the seed data doesn't have (new orders, later patches)
  for itemID, l in pairs(ns.db.writs) do
    if not byItem[itemID] and l.name then
      local writ = { itemID = itemID, tier = l.tier, prof = l.prof, name = l.name, qty = l.qty or 1, learnedOnly = true }
      ApplyLearned(writ)
      list[#list + 1] = writ
      Index(writ)
      ns.Items:TrackWritItem(writ)
    end
  end
end

-- Resolve names of orders listed only by item ID.
function Writs:ResolveNames()
  for _, writ in ipairs(list) do
    if not writ.name then
      ns.Items:Load(writ.itemID, function(itemID, itemName)
        local name = WritNameFromItemName(itemName)
        if name and not writ.name then
          writ.name = name
          ns.db.writNames[itemID] = name
          byName[name] = writ
          ns.Items:TrackWritItem(writ)
          ns:Fire("WRITS_UPDATED")
        end
      end)
    end
  end
end

function Writs:All() return list end
function Writs:Get(itemID) return byItem[itemID] end
function Writs:GetByQuest(questID) return byQuest[questID] end

-- Is this bag item a writ? Unknown writs are added on the fly.
function Writs:IsWritItem(itemID, itemName)
  if byItem[itemID] then return true end
  local name = WritNameFromItemName(itemName)
  if not name then return false end
  local l = Learned(itemID)
  l.name = name
  local writ = { itemID = itemID, name = name, qty = 1, learnedOnly = true }
  ApplyLearned(writ)
  list[#list + 1] = writ
  Index(writ)
  ns.Items:TrackWritItem(writ)
  ns:Fire("WRITS_UPDATED")
  return true
end

function Writs:LearnQuestID(itemID, questID)
  local writ = byItem[itemID]
  if not writ or not questID then return end
  if writ.questID == questID then
    if writ.questDerived then writ.questDerived, writ.questVerified = nil, true end
    Learned(itemID).questID = questID
    return
  end
  if writ.questDerived then
    ns:Log("W", ("writ %s: the bag item says quest %d, not the derived %d"):format(writ.name or itemID, questID, writ.questID))
    if byQuest[writ.questID] == writ then byQuest[writ.questID] = nil end
  end
  writ.questID, writ.questDerived = questID, nil
  byQuest[questID] = writ
  Learned(itemID).questID = questID
end

---------------------------------------------------------------------------
-- Check derived quest IDs against the quest titles ("Craftsman's Writ: <item>"). Titles not in
-- the client's cache are requested from the server a few per frame. English clients only (the
-- writ names in the data are English); other clients keep the derived IDs.
---------------------------------------------------------------------------
local verifyPending = {}
local verifyStats = { confirmed = 0, wrong = 0, asked = 0 }

local function CheckTitle(writ, title)
  if type(title) ~= "string" or title == "" or U.IsSecret(title) or not writ.name then return nil end
  if title == PREFIX .. ": " .. writ.name then return true end
  return false
end

local function Verified(writ, title)
  local result = CheckTitle(writ, title)
  if result == true then
    writ.questVerified = true
    verifyStats.confirmed = verifyStats.confirmed + 1
  elseif result == false then
    verifyStats.wrong = verifyStats.wrong + 1
    ns:Log("W", ("writ %s: quest %d is '%s', not this writ; not using it"):format(writ.name, writ.questID, title))
    if byQuest[writ.questID] == writ then byQuest[writ.questID] = nil end
    writ.questID, writ.questDerived = nil, nil
  end
  return result
end

function Writs:VerifyQuestIDs()
  local QL = C_QuestLog
  if not (QL and QL.GetTitleForQuestID) then return end
  local locale = GetLocale and GetLocale() or "enUS"
  if locale ~= "enUS" and locale ~= "enGB" then return end
  local ask = {}
  for _, writ in ipairs(list) do
    if writ.questDerived and not writ.questVerified and writ.name then
      if Verified(writ, QL.GetTitleForQuestID(writ.questID)) == nil then ask[#ask + 1] = writ end
    end
  end
  if QL.RequestLoadQuestByID then
    for i, writ in ipairs(ask) do
      verifyPending[writ.questID] = writ
      ns.After(0.05 * i, function()
        verifyStats.asked = verifyStats.asked + 1
        QL.RequestLoadQuestByID(writ.questID)
      end, "writ quest request")
    end
  end
  ns.After(0.05 * #ask + 5, function()
    local unconfirmed = 0
    for _ in pairs(verifyPending) do unconfirmed = unconfirmed + 1 end
    ns:Log("I", ("writ quest IDs: %d confirmed by title, %d wrong and dropped, %d unconfirmed (still used)"):format(
      verifyStats.confirmed, verifyStats.wrong, unconfirmed))
    local today = {}
    for _, writ in ipairs(list) do
      if Writs:DoneToday(writ) then today[#today + 1] = ("%s (%s)"):format(writ.name or "?", tostring(writ.questID)) end
    end
    ns:Log("I", ("writs done on this character: %d of %d | handed in today: %d%s"):format(Writs:DoneCount(), #list,
      #today, #today > 0 and (": " .. table.concat(today, ", ")) or ""))
    ns:Fire("WRITS_UPDATED")
  end, "writ quest check summary")
end

ns:On("QUEST_DATA_LOAD_RESULT", function(_, questID, success)
  local writ = verifyPending[questID]
  if writ then
    verifyPending[questID] = nil
    if success and writ.questDerived then Verified(writ, C_QuestLog.GetTitleForQuestID(questID)) end
  end
  if Writs.OnSupplyTitleLoaded then Writs:OnSupplyTitleLoaded(questID, success) end
end)

---------------------------------------------------------------------------
-- Rewards
---------------------------------------------------------------------------
-- Reputation a writ gives this character: what it got for its last writ of that tier, else the
-- guide value with the reputation bonus (Diplomat perk, Human racial) seen on another tier.
-- A character with no turn-ins yet uses the writ's own average from any character's turn-ins.
-- Returns rep, observed (from turn-ins), source: "yours" | "writ" | "bonus" | "guide".
function Writs:GetRep(writ)
  local base = writ.tier and ns.Data.WRIT_REP[writ.tier]
  local own = base and ns.char and ns.char.tierRep and ns.char.tierRep[writ.tier]
  if own then return own, true, "yours" end
  if not base or not (ns.char and ns.char.repBonus) then
    local l = ns.db.writs[writ.itemID]
    if l and l.rep and l.rep.n and l.rep.n > 0 then
      return math.floor(l.rep.sum / l.rep.n + 0.5), true, "writ"
    end
    if not base then return nil, false, nil end
  end
  local bonus = self:RepBonus()
  if bonus ~= 1 then return math.floor(base * bonus + 0.5), false, "bonus" end
  return base, false, "guide"
end

-- This character's reputation bonus (1.1 = +10%), seen on its last writ turn-in.
function Writs:RepBonus()
  return (ns.char and ns.char.repBonus) or 1
end

-- Reputation for a Notarized Shipping Container (a Forged Delivery Receipt on an empty crate).
function Writs:ReceiptRep()
  return math.floor(ns.Data.SUPPLY.receiptRep * self:RepBonus() + 0.5)
end

-- Average coin pouch money for a tier: your own average, else the guide's range midpoint.
function Writs:GetCoin(tier)
  if not tier then return nil, false end
  local c = ns.db.coin[tier]
  if c and c.n and c.n > 0 then return math.floor(c.sum / c.n), true, c.n end
  local d = ns.Data.WRIT_COIN[tier]
  return d and math.floor((d.min + d.max) / 2) or nil, false, 0
end

---------------------------------------------------------------------------
-- Done, today, level
-- Since the hotfixes of December 8, 2026 each order can be completed once per character (it was
-- daily). Done = the game flags the order's quest as completed, or HCraft saw you hand it in
-- since then. Expert orders need level 20 and Artisan orders level 35.
---------------------------------------------------------------------------
function Writs:IsDone(writ)
  if writ.questID and C_QuestLog and C_QuestLog.IsQuestFlaggedCompleted
    and C_QuestLog.IsQuestFlaggedCompleted(writ.questID) then
    return true
  end
  local t = ns.char and ns.char.turnins[writ.itemID]
  return t ~= nil and t >= ns.Data.WRIT_ONE_TIME_SINCE
end

-- Handed in today (for today's counts).
function Writs:DoneToday(writ)
  local t = ns.char and ns.char.turnins[writ.itemID]
  return t ~= nil and t >= U.LastDailyReset()
end

-- The level an order needs, or nil.
function Writs:RequiredLevel(writ)
  return writ.tier and ns.Data.WRIT_LEVEL[writ.tier] or nil
end

function Writs:LevelOK(writ)
  local need = self:RequiredLevel(writ)
  if not need then return true end
  local level = UnitLevel and UnitLevel("player")
  return type(level) ~= "number" or level >= need
end

-- Not done yet, and this character is high enough to take it.
function Writs:CanDeliver(writ)
  return not self:IsDone(writ) and self:LevelOK(writ)
end

function Writs:DoneCount()
  local n = 0
  for _, writ in ipairs(list) do if self:IsDone(writ) then n = n + 1 end end
  return n
end

function Writs:HaveItemCount(writ)
  local id = writ.name and ns.Items:GetID(writ.name)
  return id and ns.Inventory:Count(id) or 0, id
end

-- Summary for the minimap tooltip and window header.
--   done / total     orders this character has done
--   doneToday, repToday    handed in today
--   ready, readyRep  in your bags, and you can hand them in
--   tooLow           in your bags, but this character's level is too low
--   spare            copies you can't hand in on this character: done orders, and second copies
function Writs:Summary()
  local s = { done = 0, total = #list, doneToday = 0, repToday = 0, inBags = 0, readyRep = 0, ready = 0, tooLow = 0, spare = 0,
    byTier = { J = 0, E = 0, A = 0 } }
  for _, writ in ipairs(list) do
    local done = self:IsDone(writ)
    local rep = self:GetRep(writ) or 0
    if done then s.done = s.done + 1 end
    if self:DoneToday(writ) then
      s.doneToday = s.doneToday + 1
      s.repToday = s.repToday + rep
    end
    local carried = ns.Inventory:GetWritCount(writ.itemID)
    if carried > 0 then
      s.inBags = s.inBags + carried
      if writ.tier then s.byTier[writ.tier] = s.byTier[writ.tier] + carried end
      if done then
        s.spare = s.spare + carried
      else
        s.spare = s.spare + carried - 1
        if self:LevelOK(writ) then
          s.ready = s.ready + 1
          s.readyRep = s.readyRep + rep
        else
          s.tooLow = s.tooLow + 1
        end
      end
    end
  end
  s.sealed = {}
  for _, sw in ipairs(ns.Data.SEALED_WRITS) do
    s.sealed[sw.tier] = ns.Inventory:GetSealedWritCount(sw.itemID)
  end
  -- other supply-camp items: containers are reputation waiting to be handed in
  local S, inv = ns.Data.SUPPLY, ns.Inventory
  s.containers = inv:BagCount(S.container)
  s.containerRep = s.containers * self:ReceiptRep()
  s.receipts = inv:BagCount(S.receipt)
  s.quills = inv:BagCount(S.quill)
  s.label = self:LabelState()
  s.quests = self:SupplyQuests()
  return s
end

local function LabelCarried()
  for _, id in ipairs(ns.Data.SUPPLY.labels) do
    if ns.Inventory:BagCount(id) > 0 then return true end
  end
  return false
end

-- The one-time Shipping Label quest: "carried" (the label is in your bags), "todo" (not done on
-- this character yet), or nil (done, or no supply faction yet).
function Writs:LabelState()
  local info = ns.Reputation:GetFactionInfo()
  if not (info and info.labelQuest) then return nil end
  if LabelCarried() then return "carried" end
  if C_QuestLog and C_QuestLog.IsQuestFlaggedCompleted and not C_QuestLog.IsQuestFlaggedCompleted(info.labelQuest) then
    return "todo"
  end
  return nil
end

---------------------------------------------------------------------------
-- One-time supply quests at the crate officer (Marcy Baker / Dokimi): the Shipping Label, then
-- "You're Hired!" (3 more stocked crates) and "Special Deliveries" (3 writs), added by the
-- hotfixes of December 8, 2026. The two new quests' IDs aren't public yet: HCraft recognises them
-- by their rewards (a Sealed Journeyman's Writ; a choice of sealed writs) when a character sees,
-- takes or hands in one, and keeps them for all your characters.
---------------------------------------------------------------------------
local SUPPLY_STEPS = { "label", "hired", "special" }

function Writs:SupplyQuestID(key)
  local info = ns.Reputation:GetFactionInfo()
  if not info then return nil end
  if key == "label" then return info.labelQuest end
  local learned = ns.db.supplyQuests[info.side]
  return info[key .. "Quest"] or (learned and learned[key])
end

-- Each step: { key, questID, state, rep, favor, have, need }. state is "done", "ready" (complete:
-- hand it in), "active" (in your log), "carried" (the label is in your bags), "open" (you can
-- take it), "locked" (do the one before first) or "unknown" (open, unless you've done it already:
-- HCraft hasn't seen this quest yet). rep includes this character's reputation bonus.
function Writs:SupplyQuests()
  local info = ns.Reputation:GetFactionInfo()
  if not info then return nil end
  local QL, S = C_QuestLog, ns.Data.SUPPLY
  local out, prevDone = {}, true
  for i, key in ipairs(SUPPLY_STEPS) do
    local id = self:SupplyQuestID(key)
    local step = { key = key, questID = id, need = S[key .. "Need"], favor = S[key .. "Favor"],
      rep = math.floor(S[key .. "Rep"] * self:RepBonus() + 0.5) }
    if id and QL and QL.IsQuestFlaggedCompleted and QL.IsQuestFlaggedCompleted(id) then
      step.state = "done"
    elseif id and QL and QL.GetLogIndexForQuestID and QL.GetLogIndexForQuestID(id) then
      step.state = (QL.ReadyForTurnIn and QL.ReadyForTurnIn(id)) and "ready" or "active"
      local objectives = QL.GetQuestObjectives and QL.GetQuestObjectives(id)
      local o = type(objectives) == "table" and objectives[1]
      if o and type(o.numFulfilled) == "number" and type(o.numRequired) == "number" then
        step.have, step.need = o.numFulfilled, o.numRequired
      end
    elseif key == "label" and LabelCarried() then
      step.state = "carried"
    elseif not prevDone then
      step.state = "locked"
    else
      step.state = id and "open" or "unknown"
    end
    if key == "special" and not step.have and step.state ~= "done" then
      -- writs delivered since the hotfixes count before you take the quest
      step.have = math.min(step.need, self:DoneCount())
    end
    prevDone = step.state == "done"
    out[i] = step
  end
  return out
end

-- The quest's name: the game's own title once known, else the English one.
function Writs:SupplyQuestName(step)
  local id = step.questID
  local title = id and C_QuestLog and C_QuestLog.GetTitleForQuestID and C_QuestLog.GetTitleForQuestID(id)
  if type(title) == "string" and title ~= "" and not U.IsSecret(title) then return title end
  if step.key == "label" then return U.LocalItemName(ns.Data.SUPPLY.labels[1], "Shipping Label") end
  return ns.Data.SUPPLY.titles[step.key]
end

-- What to do next for one step, as a short coloured line.
function Writs:SupplyQuestStatus(step, steps)
  local info = ns.Reputation:GetFactionInfo()
  local npc = info and info.crateNPC or "?"
  local rep = U.Commas(step.rep)
  local counted = step.key == "special" and step.have
    and U.Color(U.COLOR.gray, L[" (%d/%d writs done)"]:format(step.have, step.need)) or ""
  if step.state == "done" then
    return U.Color(U.COLOR.green, L["done"])
  elseif step.state == "ready" then
    return U.Color(U.COLOR.yellow, L["complete: hand it in to %s (+%s rep)"]:format(npc, rep))
  elseif step.state == "active" then
    local text = step.key == "hired" and L["%d/%d crates handed in"] or L["%d/%d writs delivered"]
    return U.Color(U.COLOR.white, text:format(step.have or 0, step.need or 0))
  elseif step.state == "carried" then
    return U.Color(U.COLOR.yellow, L["in your bags: hand it to %s (+%s rep)"]:format(npc, rep))
  elseif step.state == "locked" then
    local prev = steps and steps[step.key == "special" and 2 or 1]
    return U.Color(U.COLOR.gray, L["after %s"]:format(prev and self:SupplyQuestName(prev) or "?")) .. counted
  elseif step.key == "label" then
    return U.Color(U.COLOR.green, L["+%s rep: it comes with your first crate"]:format(rep))
  elseif step.state == "unknown" then
    return U.Color(U.COLOR.green, L["+%s rep at %s, if not done yet"]:format(rep, npc)) .. counted
  end
  return U.Color(U.COLOR.green, L["+%s rep at %s"]:format(rep, npc)) .. counted
end

-- One line for the window header when a supply quest wants something from you now, else nil.
function Writs:SupplyHeaderText()
  local steps = self:SupplyQuests()
  if not steps then return nil end
  for _, step in ipairs(steps) do
    if step.state == "carried" then
      return U.Color(U.COLOR.yellow, L["Shipping Label in your bags: hand it in for +%s rep"]:format(U.Commas(step.rep)))
    elseif step.state == "ready" then
      return U.Color(U.COLOR.yellow, L["%s is complete: hand it in for +%s rep"]:format(self:SupplyQuestName(step), U.Commas(step.rep)))
    end
  end
  return nil
end

-- Recognising the two new quests ---------------------------------------------------------------
local sealedTier
local function SealedTier(itemID)
  if not sealedTier then
    sealedTier = {}
    for _, sw in ipairs(ns.Data.SEALED_WRITS) do sealedTier[sw.itemID] = sw.tier end
  end
  return itemID and sealedTier[itemID]
end

-- "special" offers a choice of sealed writs; "hired" gives a Sealed Journeyman's Writ.
local function KindFromRewards(rewards, choices)
  local n = 0
  for _, id in ipairs(choices) do if SealedTier(id) then n = n + 1 end end
  if n >= 2 then return "special" end
  for _, id in ipairs(rewards) do if SealedTier(id) == "J" then return "hired" end end
  return nil
end

local function KindFromTitle(title)
  if type(title) ~= "string" or U.IsSecret(title) then return nil end
  title = title:gsub("\226\128\153", "'"):lower() -- a typographic apostrophe counts too
  for kind, t in pairs(ns.Data.SUPPLY.titles) do
    if title == t:lower() then return kind end
  end
  return nil
end

local doubted = {}
function Writs:LearnSupplyQuest(questID, kind, how)
  local info = ns.Reputation:GetFactionInfo()
  if not (info and type(questID) == "number" and questID > 0 and kind) then return end
  if questID == info.labelQuest or byQuest[questID] then return end
  local builtIn = info[kind .. "Quest"]
  if builtIn then
    -- the built-in ID wins; a quest that looks like this one under another ID is worth a look
    if builtIn ~= questID and not doubted[questID] then
      doubted[questID] = true
      ns:Log("W", ("quest %d looks like %s (%s, from %s), but HCraft has %d for it"):format(questID, kind, info.side, how, builtIn))
    end
    return
  end
  local t = ns.db.supplyQuests[info.side] or {}
  ns.db.supplyQuests[info.side] = t
  if t[kind] == questID or (t[kind] and how == "title") then return end
  t[kind] = questID
  ns:Log("I", ("supply quest %s = %d (%s, from %s)"):format(kind, questID, info.side, how))
  ns:Fire("WRITS_UPDATED")
end

local function ItemList(count, info, ...)
  local ids = {}
  for i = 1, (count and count(...)) or 0 do
    local id = select(6, info(i, ...))
    if type(id) == "number" then ids[#ids + 1] = id end
  end
  return ids
end

-- The quest window (offer or reward) shows a quest: is it one of the two?
local function CheckQuestFrame(how)
  local questID = GetQuestID and GetQuestID()
  if not questID or questID == 0 or byQuest[questID] then return end
  local rewards, choices = {}, {}
  if GetQuestItemInfo then
    rewards = ItemList(GetNumQuestRewards and function() return GetNumQuestRewards() end, function(i) return GetQuestItemInfo("reward", i) end)
    choices = ItemList(GetNumQuestChoices and function() return GetNumQuestChoices() end, function(i) return GetQuestItemInfo("choice", i) end)
  end
  local kind = KindFromRewards(rewards, choices)
  if kind then Writs:LearnSupplyQuest(questID, kind, how) return end
  kind = KindFromTitle(GetTitleText and GetTitleText())
  if kind then Writs:LearnSupplyQuest(questID, kind, "title") end
end
Writs.CheckQuestFrame = CheckQuestFrame

-- Quests in your log.
function Writs:LearnSupplyQuestsFromLog()
  local QL = C_QuestLog
  if not (QL and QL.GetNumQuestLogEntries and QL.GetInfo) then return end
  for i = 1, QL.GetNumQuestLogEntries() or 0 do
    local entry = QL.GetInfo(i)
    local id = entry and not entry.isHeader and entry.questID
    if id and not byQuest[id] then
      local rewards = GetQuestLogRewardInfo and ItemList(GetNumQuestLogRewards, GetQuestLogRewardInfo, id) or {}
      local choices = GetQuestLogChoiceInfo and ItemList(GetNumQuestLogChoices, GetQuestLogChoiceInfo, id) or {}
      local kind = KindFromRewards(rewards, choices)
      if kind then
        self:LearnSupplyQuest(id, kind, "quest log")
      else
        kind = KindFromTitle(entry.title or (QL.GetTitleForQuestID and QL.GetTitleForQuestID(id)))
        if kind then self:LearnSupplyQuest(id, kind, "title") end
      end
    end
  end
end

-- Done before HCraft knew them: look among the quests this character has completed, by their
-- English titles (English clients; other clients learn them when a character takes one).
local titlePending = {}
function Writs:FindSupplyQuestsByTitle()
  local QL = C_QuestLog
  local info = ns.Reputation:GetFactionInfo()
  if not (info and info.labelQuest and ns.isEnglish and QL and QL.GetAllCompletedQuestIDs and QL.GetTitleForQuestID) then return end
  if self:SupplyQuestID("hired") and self:SupplyQuestID("special") then return end
  local ok, ids = pcall(QL.GetAllCompletedQuestIDs)
  if not ok or type(ids) ~= "table" then return end
  local asked = 0
  for _, id in ipairs(ids) do
    if type(id) == "number" and id > info.labelQuest and id < info.labelQuest + 20000 and not byQuest[id] then
      local title = QL.GetTitleForQuestID(id)
      if title then
        local kind = KindFromTitle(title)
        if kind then self:LearnSupplyQuest(id, kind, "title") end
      elseif QL.RequestLoadQuestByID and asked < 40 then
        asked = asked + 1
        titlePending[id] = true
        ns.After(0.1 * asked, function() QL.RequestLoadQuestByID(id) end, "supply quest title")
      end
    end
  end
end

function Writs:OnSupplyTitleLoaded(questID, success)
  if not titlePending[questID] then return end
  titlePending[questID] = nil
  local kind = success and KindFromTitle(C_QuestLog.GetTitleForQuestID(questID))
  if kind then self:LearnSupplyQuest(questID, kind, "title") end
end

ns:On("QUEST_DETAIL", function() CheckQuestFrame("quest offer") end)

function Writs:Zones()
  local seen, zones = {}, {}
  for _, writ in ipairs(list) do
    if writ.zone and not seen[writ.zone] then
      seen[writ.zone] = true
      zones[#zones + 1] = writ.zone
    end
  end
  table.sort(zones)
  return zones
end

function Writs:Continent(writ)
  return (writ.zone and ns.Data.ZONE_CONTINENT[writ.zone]) or "Unknown zone"
end

---------------------------------------------------------------------------
-- Filtering and grouping (shared by the window tab and the auction house tab)
--   opts.rep      = tier ("J" | "E" | "A") or nil
--   opts.zone     = zone name, "continent:Kalimdor", "continent:Eastern Kingdoms" or nil
--   opts.prof     = profession or nil
--   opts.inBags   = only writs you carry
--   opts.hideDone = hide orders this character has done
--   opts.search   = text to find in item, customer or zone
---------------------------------------------------------------------------
function Writs:Filter(opts)
  opts = opts or {}
  local out = {}
  local search = opts.search and opts.search ~= "" and opts.search:lower() or nil
  local continent = opts.zone and opts.zone:match("^continent:(.+)$")
  for _, writ in ipairs(list) do
    local ok = true
    if opts.rep then ok = writ.tier == opts.rep end
    if ok and opts.zone then
      if continent then ok = self:Continent(writ) == continent else ok = writ.zone == opts.zone end
    end
    if ok and opts.prof then ok = writ.prof == opts.prof end
    if ok and opts.inBags then ok = ns.Inventory:GetWritCount(writ.itemID) > 0 end
    if ok and opts.hideDone then ok = not self:IsDone(writ) end
    if ok and search then
      local hay = ((writ.name or "") .. " " .. (writ.npc or "") .. " " .. (writ.zone or "") .. " " .. (writ.prof or "")):lower()
      if not ns.isEnglish then -- the names the player sees, too
        hay = hay .. " " .. ((U.LocalItemName(ns.Items:GetID(writ.name), "") or "") .. " " .. (writ.prof and L[writ.prof] or "")
          .. " " .. (self:ZoneText(writ.zone) or "")):lower()
      end
      ok = hay:find(search, 1, true) ~= nil
    end
    if ok then out[#out + 1] = writ end
  end
  return out
end

local CONTINENT_ORDER = { ["Kalimdor"] = 1, ["Eastern Kingdoms"] = 2, ["Unknown zone"] = 3 }

-- Group writs for display. mode: "zone" (continent, then zone), "rep", "prof" or "none".
-- Returns { { key, title, writs = {...}, rep = n|nil }, ... } in display order.
function Writs:Group(writs, mode)
  if mode == "none" then return { { key = "all", title = nil, writs = writs } } end
  local groups, byKey = {}, {}
  local function Get(key, title, sortKey)
    local g = byKey[key]
    if not g then
      g = { key = key, title = title, sortKey = sortKey, writs = {} }
      byKey[key] = g
      groups[#groups + 1] = g
    end
    return g
  end
  for _, writ in ipairs(writs) do
    local g
    if mode == "rep" then
      local tier = writ.tier or "?"
      local rep = ns.Data.WRIT_REP[tier]
      g = Get("rep:" .. tier, rep and L["%s - %d rep"]:format(U.TIER_NAME[tier], rep) or L["Unknown tier"], U.TIER_ORDER[tier] or 9)
    elseif mode == "prof" then
      g = Get("prof:" .. (writ.prof or "?"), writ.prof and L[writ.prof] or L["Unknown profession"], writ.prof or "zzz")
    else
      local continent = self:Continent(writ)
      local zone = writ.zone or "Unknown zone"
      g = Get("zone:" .. zone, writ.zone or L["Unknown zone"], ("%d %s"):format(CONTINENT_ORDER[continent] or 9, zone))
      g.continent, g.zone = continent, writ.zone
    end
    g.writs[#g.writs + 1] = writ
  end
  for _, g in ipairs(groups) do
    -- the zone's reputation if all its writs share a tier
    local rep, mixed
    for _, writ in ipairs(g.writs) do
      local r = writ.tier and ns.Data.WRIT_REP[writ.tier]
      if rep and r and r ~= rep then mixed = true end
      rep = rep or r
    end
    g.rep = (not mixed) and rep or nil
  end
  table.sort(groups, function(a, b) return a.sortKey < b.sortKey end)
  return groups
end

---------------------------------------------------------------------------
-- Learning from turn-ins
---------------------------------------------------------------------------
local pending          -- snapshot taken when the turn-in window opens
local recentGain       -- { amount, at } last reputation gain
local repWaiting       -- { writ, at } waiting for the reputation update after a turn-in
local pouchLoot        -- { tier, money } while a coin pouch loot window is open

local function WritFromQuest(questID)
  local writ = byQuest[questID]
  if writ then return writ end
  local title = C_QuestLog and C_QuestLog.GetTitleForQuestID and C_QuestLog.GetTitleForQuestID(questID)
  local name = WritNameFromItemName(title)
  writ = name and byName[name]
  if writ then Writs:LearnQuestID(writ.itemID, questID) end
  return writ
end

-- The tier whose reputation (with this character's bonus) is nearest to a turn-in's.
local function TierFromRep(amount)
  local bonus = Writs:RepBonus()
  local best, bestDiff
  for tier, base in pairs(ns.Data.WRIT_REP) do
    local diff = math.abs(amount / bonus - base)
    if not bestDiff or diff < bestDiff then best, bestDiff = tier, diff end
  end
  return best
end

local function RecordRep(writ, amount)
  if not amount or amount <= 0 or amount > 2000 then return end
  local l = Learned(writ.itemID)
  l.rep = l.rep or { sum = 0, n = 0 }
  l.rep.sum = l.rep.sum + amount
  l.rep.n = l.rep.n + 1
  if not writ.tier then
    writ.tier = TierFromRep(amount)
    l.tier = writ.tier
  end
  -- what this character gets per tier, and its bonus over the guide value (in 5% steps). A
  -- reward far from the guide value means Blizzard changed it: keep what you got for this tier,
  -- but don't turn it into a bonus for the other tiers.
  local base = ns.Data.WRIT_REP[writ.tier]
  local ratio = base and amount / base
  if ratio and ratio >= 0.5 and ratio <= 3 then
    ns.char.tierRep[writ.tier] = amount
    if ratio >= 0.9 and ratio <= 1.5 then
      ns.char.repBonus = math.floor(ratio * 20 + 0.5) / 20
    else
      ns:Log("W", ("writ %s gave %d reputation, but HCraft's %s value is %d: has Blizzard changed it?"):format(
        writ.name or writ.itemID, amount, writ.tier, base))
    end
  end
end

local function RecordCoin(tier, copper)
  if not tier or not copper or copper <= 0 then return end
  local c = ns.db.coin[tier] or { sum = 0, n = 0 }
  ns.db.coin[tier] = c
  c.sum = c.sum + copper
  c.n = c.n + 1
end

local function CurrentZone()
  local zone = (GetRealZoneText and GetRealZoneText()) or (GetZoneText and GetZoneText())
  if (not zone or zone == "") and C_Map and C_Map.GetBestMapForUnit then
    local mapID = C_Map.GetBestMapForUnit("player")
    local info = mapID and C_Map.GetMapInfo(mapID)
    zone = info and info.name
  end
  return zone ~= "" and zone or nil
end

local ZONE_TYPE = Enum and Enum.UIMapType and Enum.UIMapType.Zone or 3

-- Where you stand, on your zone's map: { m = uiMapID, x, y (0-1) }, zone = true if that map is a
-- zone map (not a building or cave inside one). Nil where the client hides the position.
local function PlayerSpot()
  if not (C_Map and C_Map.GetBestMapForUnit and C_Map.GetPlayerMapPosition and C_Map.GetMapInfo) then return nil end
  local mapID = C_Map.GetBestMapForUnit("player")
  local info = mapID and C_Map.GetMapInfo(mapID)
  local steps = 0
  while info and info.mapType and info.mapType > ZONE_TYPE and (info.parentMapID or 0) > 0 and steps < 5 do
    mapID, steps = info.parentMapID, steps + 1 -- a building or cave: use the zone around it
    info = C_Map.GetMapInfo(mapID)
  end
  local pos = mapID and C_Map.GetPlayerMapPosition(mapID, "player")
  if not pos or U.IsSecret(pos) then return nil end
  local x, y = pos:GetXY()
  if not x or U.IsSecret(x) or (x == 0 and y == 0) then return nil end
  return { m = mapID, x = math.floor(x * 1000 + 0.5) / 1000, y = math.floor(y * 1000 + 0.5) / 1000 },
    info and info.mapType == ZONE_TYPE
end
Writs.PlayerSpot = PlayerSpot

ns:On("QUEST_ACCEPTED", function(_, a, b)
  local questID = b or a -- older clients pass (questLogIndex, questID)
  if type(questID) == "number" then WritFromQuest(questID) end
end)

ns:On("QUEST_COMPLETE", function()
  local questID = GetQuestID and GetQuestID()
  if not questID or questID == 0 then return end
  local writ = WritFromQuest(questID)
  if not writ then CheckQuestFrame("quest reward") return end
  pending = { writ = writ, questID = questID, npc = UnitName("npc") }
  -- Remember the reward items: they are the coin pouches.
  if GetNumQuestRewards and GetQuestItemLink then
    for i = 1, GetNumQuestRewards() do
      local id = U.ItemIDFromLink(GetQuestItemLink("reward", i))
      if id then
        ns.db.pouches[id] = true
        Learned(writ.itemID).pouch = id
      end
    end
  end
end)

ns:On("QUEST_TURNED_IN", function(_, questID, _, money)
  local writ = (pending and pending.questID == questID and pending.writ) or WritFromQuest(questID)
  if not writ then return end
  local l = Learned(writ.itemID)
  ns.char.turnins[writ.itemID] = U.Now()
  if pending and pending.writ == writ and pending.npc and not U.IsSecret(pending.npc) then l.npc = pending.npc end
  local zone = CurrentZone()
  if zone and (ns.isEnglish or not writ.zone) then l.zone = zone end -- keep the English zone names on other clients
  if writ.tier then l.tier = writ.tier end
  if writ.prof then l.prof = writ.prof end
  ApplyLearned(writ)
  -- where the customer stands, for waypoints; and the zone's map ID if the built-in list lacks it
  local spot, isZone = PlayerSpot()
  if spot then
    l.pos = spot
    if isZone and writ.zone and not ns.Data.ZONE_MAP[writ.zone] then ns.db.zoneMaps[writ.zone] = spot.m end
  end
  ns:Log("I", ("turned in %s (#%d, quest %s) to %s in %s at %s"):format(writ.name or "?", writ.itemID, tostring(questID),
    tostring(l.npc), tostring(zone), spot and ("%d %.1f, %.1f"):format(spot.m, spot.x * 100, spot.y * 100) or "?"))
  if money and not U.IsSecret(money) and money > 0 then RecordCoin(writ.tier, money) end
  -- Coin pouches share one item ID across tiers, so remember the order they were earned in.
  local q = ns.char.pouchQueue
  q[#q + 1] = writ.tier or "?"
  while #q > 50 do table.remove(q, 1) end
  -- The reputation update can arrive just before or just after this event.
  if recentGain and GetTime() - recentGain.at < 2 then
    RecordRep(writ, recentGain.amount)
    ns:Log("I", ("  reputation +%s"):format(tostring(recentGain.amount)))
    recentGain = nil
  else
    repWaiting = { writ = writ, at = GetTime() }
  end
  pending = nil
  ns:Fire("WRITS_UPDATED")
end)

ns:Subscribe("REPUTATION_GAINED", function(_, amount)
  if repWaiting and GetTime() - repWaiting.at < 5 then
    RecordRep(repWaiting.writ, amount)
    ns:Log("I", ("  reputation +%s for %s"):format(tostring(amount), repWaiting.writ.name or "?"))
    repWaiting = nil
    ns:Fire("WRITS_UPDATED")
  else
    recentGain = { amount = amount, at = GetTime() }
  end
end)

-- Coin pouches: money gained while a pouch's loot window is open, credited to the oldest
-- writ tier you earned a pouch from.
local function IsPouch(itemID)
  return itemID == ns.Data.COIN_POUCH_ITEM or ns.db.pouches[itemID] ~= nil
end

ns:On("LOOT_OPENED", function()
  if not (GetNumLootItems and GetLootSourceInfo) then return end
  for slot = 1, GetNumLootItems() do
    local guid = GetLootSourceInfo(slot)
    if type(guid) == "string" and guid:find("^Item%-") and C_Item and C_Item.GetItemIDByGUID then
      local ok, itemID = pcall(C_Item.GetItemIDByGUID, guid)
      if ok and itemID and IsPouch(itemID) then
        local tier = table.remove(ns.char.pouchQueue, 1) or "?"
        pouchLoot = { tier = tier, money = GetMoney() }
        return
      end
    end
  end
end)

ns:On("LOOT_CLOSED", function()
  local p = pouchLoot
  pouchLoot = nil
  if not p then return end
  ns.After(0.5, function()
    local gained = GetMoney() - p.money
    if gained > 0 then
      RecordCoin(p.tier, gained)
      ns:Log("I", ("coin pouch (%s): %s"):format(tostring(p.tier), U.Money(gained)))
      ns:Fire("WRITS_UPDATED")
    end
  end)
end)

ns:Subscribe("DB_READY", function() Writs:Build() end)
ns:Subscribe("LOGIN", function()
  Writs:ResolveNames()
  ns.After(3, function() Writs:VerifyQuestIDs() end, "writ quest check")
end)

ns:AddCommand("writs", L["print a summary of your writs"], function()
  local s = Writs:Summary()
  ns:Print((L["%d of %d writs done on this character. Today: %d turned in (+%d rep). In bags: %d ready (+%d rep), %d need a higher level, %d spare copies."])
    :format(s.done, s.total, s.doneToday, s.repToday, s.ready, s.readyRep, s.tooLow, s.spare))
  for _, step in ipairs(s.quests or {}) do
    if step.state ~= "done" then ns:Print(("%s: %s"):format(Writs:SupplyQuestName(step), Writs:SupplyQuestStatus(step, s.quests))) end
  end
end)

ns:AddDiagnostic("writs", function()
  local s = Writs:Summary()
  local withQuest, inBags = 0, 0
  for _, w in ipairs(Writs:All()) do
    if w.questID then withQuest = withQuest + 1 end
    if ns.Inventory:GetWritCount(w.itemID) > 0 then inBags = inBags + 1 end
  end
  ns:Log("I", ("writs: %d known, %d with quest IDs, %d in bags | done %d | today %d delivered (+%d rep) | %d ready (+%d rep), %d too high, %d spare | sealed J/E/A %d/%d/%d | learned item IDs: %d"):format(
    #Writs:All(), withQuest, inBags, s.done, s.doneToday, s.repToday, s.ready, s.readyRep, s.tooLow, s.spare,
    s.sealed.J or 0, s.sealed.E or 0, s.sealed.A or 0, U.Count(ns.db.items)))
  local derived, verified, done = 0, 0, {}
  for _, w in ipairs(Writs:All()) do
    if w.questDerived then derived = derived + 1 end
    if w.questVerified then verified = verified + 1 end
    if Writs:IsDone(w) then done[#done + 1] = tostring(w.questID or w.itemID) end
  end
  ns:Log("I", ("writ quest IDs: %d derived from the item ID, %d confirmed by title | done: %s"):format(
    derived, verified, #done > 0 and table.concat(done, " ") or "none"))
  local q = {}
  for _, step in ipairs(s.quests or {}) do q[#q + 1] = ("%s %s %s"):format(step.key, tostring(step.questID), step.state) end
  ns:Log("I", ("supply quests: %s | level %s"):format(#q > 0 and table.concat(q, ", ") or "no faction", tostring(UnitLevel and UnitLevel("player"))))
  local spots, maps = 0, {}
  for _, l in pairs(ns.db.writs) do if l.pos then spots = spots + 1 end end
  for zone, id in pairs(ns.db.zoneMaps) do maps[#maps + 1] = ("%s=%s"):format(zone, tostring(id)) end
  table.sort(maps)
  local tr = ns.char.tierRep
  ns:Log("I", ("rep this character got per tier J/E/A: %s/%s/%s, bonus x%s | containers %d, receipts %d, quills %d, Shipping Label %s | turn-in spots learned: %d | map IDs learned: %s"):format(
    tostring(tr.J), tostring(tr.E), tostring(tr.A), tostring(Writs:RepBonus()), s.containers, s.receipts, s.quills,
    tostring(s.label or "done"), spots, #maps > 0 and table.concat(maps, ", ") or "none"))
end)

---------------------------------------------------------------------------
-- A writ quest in your log marks its turn-in spot on the map: learn the zone for writs that
-- no guide lists one for.
---------------------------------------------------------------------------
function Writs:LearnZonesFromQuestLog()
  local QL = C_QuestLog
  if not (QL and QL.GetNumQuestLogEntries and QL.GetInfo and QL.GetNextWaypoint and C_Map and C_Map.GetMapInfo) then return end
  for i = 1, QL.GetNumQuestLogEntries() or 0 do
    local info = QL.GetInfo(i)
    local writ = info and not info.isHeader and info.questID and byQuest[info.questID]
    if writ and not writ.zone then
      local mapID = QL.GetNextWaypoint(info.questID)
      local map = mapID and C_Map.GetMapInfo(mapID)
      local zone = map and map.name
      if type(zone) == "string" and zone ~= "" and not U.IsSecret(zone) then
        writ.zone = zone
        Learned(writ.itemID).zone = zone
        ns:Log("I", ("turn-in zone of %s from its map marker: %s"):format(writ.name or writ.itemID, zone))
        ns:Fire("WRITS_UPDATED")
      end
    elseif writ and not ns.Data.ZONE_MAP[writ.zone] and not ns.db.zoneMaps[writ.zone] and not ns.Data.WRIT_BAD_MARKER[writ.itemID] then
      -- a zone the built-in list has no map ID for (new in Forever): take it from the marker
      local mapID = QL.GetNextWaypoint(info.questID)
      local map = mapID and C_Map.GetMapInfo(mapID)
      if map and map.mapType == ZONE_TYPE then
        ns.db.zoneMaps[writ.zone] = mapID
        ns:Log("I", ("map ID of %s from a quest marker: %d"):format(writ.zone, mapID))
      end
    end
  end
end

local zoneCheckQueued = false
local function QueueZoneCheck(delay)
  if zoneCheckQueued then return end
  zoneCheckQueued = true
  ns.After(delay or 2, function()
    zoneCheckQueued = false
    Writs:LearnZonesFromQuestLog()
    Writs:LearnSupplyQuestsFromLog()
  end, "writ zone check")
end
ns:Subscribe("LOGIN", function()
  QueueZoneCheck(6)
  ns.After(8, function() Writs:FindSupplyQuestsByTitle() end, "supply quest search")
end)
ns:On("QUEST_ACCEPTED", function() QueueZoneCheck(1) end)
ns:On("QUEST_LOG_UPDATE", function() QueueZoneCheck(10) end)

---------------------------------------------------------------------------
-- Where the customer is: map IDs, zone names in the client's language, waypoints
---------------------------------------------------------------------------
local namesScanned = false

-- uiMapID of a writ zone: built in for the classic zones, learned from your turn-ins and quest
-- markers, else found among the continents' zones by its English name (English clients).
function Writs:ZoneMapID(zone)
  if not zone then return nil end
  local id = ns.Data.ZONE_MAP[zone] or (ns.db and ns.db.zoneMaps[zone])
  if id or namesScanned or not ns.isEnglish or not (C_Map and C_Map.GetMapChildrenInfo) then return id end
  namesScanned = true
  for _, continent in ipairs({ 1414, 1415 }) do -- Kalimdor, Eastern Kingdoms
    local ok, children = pcall(C_Map.GetMapChildrenInfo, continent, ZONE_TYPE, true)
    if ok and type(children) == "table" then
      for _, info in ipairs(children) do
        local name = info.name
        if type(name) == "string" and info.mapID and ns.Data.ZONE_CONTINENT[name] and not ns.Data.ZONE_MAP[name]
          and not ns.db.zoneMaps[name] then
          ns.db.zoneMaps[name] = info.mapID
          ns:Log("I", ("map ID of %s by its name: %d"):format(name, info.mapID))
        end
      end
    end
  end
  return ns.db.zoneMaps[zone]
end

-- A writ zone's name in the client's language (the built-in names are English).
function Writs:ZoneText(zone)
  if not zone or ns.isEnglish then return zone end
  return U.MapName(ns.Data.ZONE_MAP[zone] or (ns.db and ns.db.zoneMaps[zone])) or zone
end

-- Where to deliver a writ: { mapID, x, y (0-1), source }, or nil. Best first: the spot you
-- handed it in at yourself ("yours"), the built-in coordinates ("guide"), then the marker the
-- game puts on the map for a writ quest in your log ("marker").
function Writs:Location(writ)
  local l = ns.db.writs[writ.itemID]
  local p = l and l.pos
  if p and p.m and p.x and p.y then return { mapID = p.m, x = p.x, y = p.y, source = "yours" } end
  local spot = ns.Data.WRIT_SPOTS[writ.itemID]
  local mapID = spot and self:ZoneMapID(writ.seedZone or writ.zone)
  if mapID then return { mapID = mapID, x = spot[1] / 100, y = spot[2] / 100, source = "guide" } end
  if writ.questID and not ns.Data.WRIT_BAD_MARKER[writ.itemID] and C_QuestLog and C_QuestLog.GetNextWaypoint then
    local ok, m, x, y = pcall(C_QuestLog.GetNextWaypoint, writ.questID)
    if ok and m and x and y and not U.IsSecret(x) then return { mapID = m, x = x, y = y, source = "marker" } end
  end
  return nil
end

-- The customer's coordinates as text ("62.4, 52.9"), if known.
function Writs:SpotText(writ)
  local l = ns.db.writs[writ.itemID]
  local p = l and l.pos
  if p and p.x and p.y then return ("%.1f, %.1f"):format(p.x * 100, p.y * 100) end
  local spot = ns.Data.WRIT_SPOTS[writ.itemID]
  if spot then return ("%.1f, %.1f"):format(spot[1], spot[2]) end
  return nil
end

local NOTES = {
  tower = L["Upstairs in Archmage Xylem's tower. A player reports that the NPC at 28.0, 50.0 teleports you up."],
  lightshope = L["Hand it in at Light's Hope Chapel. Players report that the quest's map marker points behind Tyr's Hand."],
  tombstone = L["Not an NPC: you hand it in at an old tombstone."],
  andorhal = L["A player also found this customer near Andorhal (45, 59)."],
  reported = L["Customer reported by one player, not confirmed yet."],
}

-- A tip about finding this writ's customer, or nil.
function Writs:Note(writ)
  local key = ns.Data.WRIT_NOTES[writ.itemID]
  return key and NOTES[key] or nil
end

local SOURCE_NOTE = {
  yours = L[" (where you handed it in before)"],
  marker = L[" (from the quest's map marker)"],
}

-- Put a map pin on the writ's customer. Prints where it is (and a tip, if there is one).
function Writs:SetWaypoint(writ)
  local name = writ.name and U.LocalItemName(ns.Items:GetID(writ.name), writ.name) or "?"
  local where = ("%s, %s"):format(writ.npc or "?", self:ZoneText(writ.zone) or "?")
  local loc = self:Location(writ)
  if not loc then
    ns:Print(L["%s: no map position known yet for %s."]:format(name, where))
  elseif U.SetWaypoint(loc.mapID, loc.x, loc.y) then
    ns:Print(L["waypoint set: %s (%.1f, %.1f)"]:format(where, loc.x * 100, loc.y * 100) .. (SOURCE_NOTE[loc.source] or ""))
  else
    ns:Print(L["%s: %s at %.1f, %.1f"]:format(name, where, loc.x * 100, loc.y * 100))
  end
  local note = self:Note(writ)
  if note then ns:Print(note) end
  return loc ~= nil
end

-- The continent a map is on (walks up the map tree), for "nearest" below.
local function ContinentOf(mapID)
  local info = mapID and C_Map and C_Map.GetMapInfo and C_Map.GetMapInfo(mapID)
  local steps = 0
  while info and info.mapType and info.mapType > 2 and (info.parentMapID or 0) > 0 and steps < 6 do
    mapID, steps = info.parentMapID, steps + 1
    info = C_Map.GetMapInfo(mapID)
  end
  return mapID
end

-- The writ in your bags you can deliver now whose customer is nearest: in your zone first
-- (closest spot), then on your continent, then anywhere. Writs whose item you have come first.
function Writs:NearestReady()
  local here = PlayerSpot()
  local hereContinent = here and ContinentOf(here.m)
  local best, bestScore
  for _, writ in ipairs(list) do
    if ns.Inventory:GetWritCount(writ.itemID) > 0 and self:CanDeliver(writ) then
      local loc = self:Location(writ)
      local score = 3000
      if loc and here and loc.mapID == here.m then
        score = math.sqrt((loc.x - here.x) ^ 2 + (loc.y - here.y) ^ 2)
      elseif loc and hereContinent and ContinentOf(loc.mapID) == hereContinent then
        score = 1000
      elseif loc then
        score = 2000
      end
      if self:HaveItemCount(writ) < (writ.qty or 1) then score = score + 10000 end
      if not bestScore or score < bestScore then best, bestScore = writ, score end
    end
  end
  return best
end

ns:AddCommand("way", L["waypoint to the nearest writ in your bags you can deliver"], function()
  local writ = Writs:NearestReady()
  if not writ then
    ns:Print(L["no writ in your bags you can deliver."])
    return
  end
  Writs:SetWaypoint(writ)
end)
