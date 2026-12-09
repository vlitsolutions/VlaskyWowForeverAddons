-- HCraft: namespace, event dispatch, internal messages, log, saved variables.
local ADDON, ns = ...

ns.name = ADDON
ns.title = "HCraft"
ns.BUILD = "0.5.0" -- code version; the .toc's Version is only re-read after a client restart
ns.Data = ns.Data or {}
ns.UI = ns.UI or {}

-- Translations: L["English text"] is this client's translation, or the English text itself.
-- Locales\<locale>.lua fill it in for their client language. The log stays in English.
ns.locale = (GetLocale and GetLocale()) or "enUS"
ns.isEnglish = ns.locale == "enUS" or ns.locale == "enGB"
ns.L = setmetatable({}, { __index = function(_, key) return key end })
local L = ns.L

local GetMeta = (C_AddOns and C_AddOns.GetAddOnMetadata) or GetAddOnMetadata
ns.version = (GetMeta and GetMeta(ADDON, "Version")) or ns.BUILD

---------------------------------------------------------------------------
-- Log
-- Kept in HCraftDB.log. WoW writes it to disk on /reload, logout or exit:
--   WTF\Account\<account>\SavedVariables\HCraft.lua
-- Levels: I info, W warning, E error, D debug, AH auction house, UI layout.
---------------------------------------------------------------------------
local LOG_MAX = 3000
local logLines = {} -- replaced by the saved table once saved variables load

local function Clean(s)
  if issecretvalue and issecretvalue(s) then return "<secret>" end -- can't inspect those
  s = tostring(s)
  s = s:gsub("|T[^|]*GoldIcon[^|]*|t", "g"):gsub("|T[^|]*SilverIcon[^|]*|t", "s"):gsub("|T[^|]*CopperIcon[^|]*|t", "c")
  s = s:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|cn[^:]*:", ""):gsub("|r", "")
  s = s:gsub("|H.-|h(.-)|h", "%1"):gsub("|T.-|t", ""):gsub("|A.-|a", "")
  return s
end
ns.CleanText = Clean

local function Stamp()
  if date then return date("%Y-%m-%d %H:%M:%S") end
  return tostring(time and time() or 0)
end

function ns:Log(level, ...)
  local parts = {}
  for i = 1, select("#", ...) do parts[i] = Clean((select(i, ...))) end
  logLines[#logLines + 1] = Stamp() .. " [" .. tostring(level) .. "] " .. table.concat(parts, " ")
  local excess = #logLines - LOG_MAX
  if excess > 200 then -- trim in batches, oldest first
    local n = #logLines
    for i = 1, LOG_MAX do logLines[i] = logLines[i + excess] end
    for i = n, LOG_MAX + 1, -1 do logLines[i] = nil end
  end
end

function ns:LogCount() return #logLines end

---------------------------------------------------------------------------
-- Errors: logged, then passed on to the normal error handler (BugSack / Lua errors).
---------------------------------------------------------------------------
local function Traceback()
  if debugstack then return debugstack(3, 12, 4) or "" end
  if debug and debug.traceback then return debug.traceback("", 3) end
  return ""
end

local reported = {}
local function Report(where, err)
  local msg = tostring(err)
  local key = where .. "|" .. msg
  local count = (reported[key] or 0) + 1
  reported[key] = count
  if count <= 3 then
    ns:Log("E", where .. ": " .. msg .. "\n" .. Traceback())
  elseif count == 4 then
    ns:Log("E", where .. ": same error again; not logging it any more this session")
  end
  local handler = geterrorhandler and geterrorhandler()
  if handler then pcall(handler, err) end
  return msg
end

local errorHandlers = {}
local function ErrorHandler(where)
  local h = errorHandlers[where]
  if not h then
    h = function(err) return Report(where, err) end
    errorHandlers[where] = h
  end
  return h
end

local unpack = unpack or table.unpack

-- Run fn(...) with errors logged instead of breaking the caller. Returns ok, results...
function ns.Call(where, fn, ...)
  local n = select("#", ...)
  if n == 0 then return xpcall(fn, ErrorHandler(where)) end
  local args = { ... }
  return xpcall(function() return fn(unpack(args, 1, n)) end, ErrorHandler(where))
end

-- Wrap a script handler or callback the same way.
function ns.Safe(where, fn)
  if type(fn) ~= "function" then return fn end
  return function(...)
    local ok, a, b, c = ns.Call(where, fn, ...)
    if ok then return a, b, c end
  end
end

function ns.After(delay, fn, where)
  C_Timer.After(delay or 0, function() ns.Call(where or "timer", fn) end)
end

function ns.NewTimer(delay, fn, where)
  return C_Timer.NewTimer(delay, function() ns.Call(where or "timer", fn) end)
end

---------------------------------------------------------------------------
-- Game events
---------------------------------------------------------------------------
local eventFrame = CreateFrame("Frame")
local handlers = {}
ns.unknownEvents = {}

function ns:On(event, fn)
  local list = handlers[event]
  if not list then
    -- An event that doesn't exist on this client must not break loading.
    local ok = pcall(eventFrame.RegisterEvent, eventFrame, event)
    if not ok then
      ns.unknownEvents[event] = true
      return false
    end
    list = {}
    handlers[event] = list
  end
  list[#list + 1] = fn
  return true
end

function ns:Off(event, fn)
  local list = handlers[event]
  if not list then return end
  for i = #list, 1, -1 do
    if list[i] == fn then table.remove(list, i) end
  end
  if #list == 0 then
    handlers[event] = nil
    pcall(eventFrame.UnregisterEvent, eventFrame, event)
  end
end

eventFrame:SetScript("OnEvent", function(_, event, ...)
  local list = handlers[event]
  if not list then return end
  for i = 1, #list do
    local fn = list[i]
    if fn then ns.Call(event, fn, event, ...) end
  end
end)

---------------------------------------------------------------------------
-- Internal messages between modules (e.g. "PRICES_UPDATED")
---------------------------------------------------------------------------
local subscribers = {}

function ns:Subscribe(message, fn)
  local list = subscribers[message]
  if not list then
    list = {}
    subscribers[message] = list
  end
  list[#list + 1] = fn
end

function ns:Fire(message, ...)
  local list = subscribers[message]
  if not list then return end
  for i = 1, #list do
    local fn = list[i]
    if fn then ns.Call(message, fn, message, ...) end
  end
end

---------------------------------------------------------------------------
-- Output (everything printed also goes to the log)
---------------------------------------------------------------------------
local PREFIX = "|cff33ff99HCraft|r:"

function ns:Print(...)
  print(PREFIX, ...)
  ns:Log("I", ...)
end

function ns:Debug(...)
  if ns.db and ns.db.settings and ns.db.settings.debug then
    print("|cff888888[VC debug]|r", ...)
    ns:Log("D", ...)
  end
end

---------------------------------------------------------------------------
-- Saved variables
---------------------------------------------------------------------------
local DB_VERSION = 1

local GLOBAL_DEFAULTS = {
  version = DB_VERSION,
  minimap = { hide = false, angle = 215 },
  window = {},
  settings = {
    includeBank = true,        -- count bank items for crate materials
    includeWritCost = true,    -- add the writ price to writ costs when you don't own the writ
    debug = false,
  },
  items = {},        -- learned item IDs: [name] = itemID
  writs = {},        -- learned writ data: [writItemID] = { name, questID, npc, zone, pos = {m, x, y}, rep = {sum,n}, pouch }
  writNames = {},    -- [writItemID] = required item name (resolved from item info)
  pouches = {},      -- [coinPouchItemID] = writ tier ("J", "E", "A")
  coin = {},         -- [tier] = { sum = copper, n = count } observed coin pouch money
  vendors = {},      -- [side][profession] = { t = time, npc = name, items = { [itemID] = {...} } }
  prices = {},       -- [houseKey][itemID] = price record (see Pricing.lua)
  lastFullScan = {}, -- [houseKey] = time()
  factionIDs = {},   -- [side] = factionID found on this client
  recipeKnown = {},  -- [characterKey][recipeItemID or "Profession:Recipe"] = true
  recipeInfo = {},   -- ["Profession:Recipe"] = { created, createdName, count, reagents = { {id, name, n} }, src, t }
  suffixItems = {},  -- [itemID] = true: gear with random "of the ..." suffixes (searched by name)
  itemKind = {},     -- [itemID] = "item" (bought per auction) | "commodity" (bought per unit), from AH searches
  crateFavor = {},   -- [crateKey] = { recent = {favor, ...}, n = turn-ins, bonus = doubled ones } from your turn-ins
  zoneMaps = {},     -- [zone name] = uiMapID learned in game (zones the built-in list doesn't have)
  supplyQuests = {}, -- [side] = { hired = questID, special = questID } recognised in game
}

local CHAR_DEFAULTS = {
  turnins = {},     -- [writItemID] = server time of the last turn-in
  repLog = {},      -- { {t = time, amount = n} } reputation gains, today only
  pouchQueue = {},  -- writ tiers of coin pouches not opened yet, oldest first
  tierRep = {},     -- [tier] = reputation this character got for its last writ of that tier
}

local function MergeDefaults(target, defaults)
  for key, value in pairs(defaults) do
    if type(value) == "table" then
      if type(target[key]) ~= "table" then target[key] = {} end
      MergeDefaults(target[key], value)
    elseif target[key] == nil then
      target[key] = value
    end
  end
  return target
end
ns.MergeDefaults = MergeDefaults

-- The hotfixes of December 8, 2026 changed the writ rules: each order once per character, and
-- 175 / 225 / 300 reputation with bigger coin pouches. What HCraft learned under the old rules is
-- dropped once: coin averages, reputation per writ and per tier, and a bonus worked out by
-- comparing a new-size reward with the old values (0.4.1 did that).
local WRIT_RULES = 2

local function MigrateWritRules(db, char)
  if (db.writRules or 1) < WRIT_RULES then
    db.coin = {}
    for _, l in pairs(db.writs) do if type(l) == "table" then l.rep = nil end end
    -- the AH tab hides orders you've done: you can't hand them in again
    if type(db.window.ahWritsFilter) == "table" then db.window.ahWritsFilter.hideDone = true end
    db.writRules = WRIT_RULES
    ns:Log("I", "writ rules of December 8, 2026: coin and reputation learned before dropped")
  end
  if (char.writRules or 1) < WRIT_RULES then
    local kept
    for tier, amount in pairs(char.tierRep) do
      local base = ns.Data.WRIT_REP[tier]
      if base and type(amount) == "number" and amount >= base * 0.9 and amount <= base * 1.5 then
        kept = kept or amount / base -- already the new size
      else
        char.tierRep[tier] = nil
      end
    end
    if kept then
      char.repBonus = math.floor(kept * 20 + 0.5) / 20
    elseif char.repBonus and char.repBonus > 1.3 then
      char.repBonus = nil -- no real bonus is that big: a new reward measured against an old value
    end
    char.writRules = WRIT_RULES
  end
end

local initialized = false

local function Initialize()
  if initialized then return end
  initialized = true

  HCraftDB = MergeDefaults(type(HCraftDB) == "table" and HCraftDB or {}, GLOBAL_DEFAULTS)
  HCraftCharDB = MergeDefaults(type(HCraftCharDB) == "table" and HCraftCharDB or {}, CHAR_DEFAULTS)
  ns.db = HCraftDB
  ns.char = HCraftCharDB
  MigrateWritRules(ns.db, ns.char)

  -- continue the saved log; lines written before loading go after it
  local saved = type(ns.db.log) == "table" and ns.db.log or {}
  for i = 1, #logLines do saved[#saved + 1] = logLines[i] end
  logLines = saved
  ns.db.log = saved

  ns:Fire("DB_READY")
end

---------------------------------------------------------------------------
-- Session header and diagnostics
---------------------------------------------------------------------------
local function LoadedAddOns()
  local out = {}
  local A = C_AddOns
  local num = (A and A.GetNumAddOns and A.GetNumAddOns()) or 0
  for i = 1, num do
    local name = A.GetAddOnInfo(i)
    if name and A.IsAddOnLoaded and A.IsAddOnLoaded(i) then
      local v = GetMeta and GetMeta(name, "Version")
      out[#out + 1] = v and (name .. " " .. v) or name
    end
  end
  return out
end

-- label: "===== session start" at login (tools/read_log.py starts there), "client" in /hcraft diag
local function LogSession(label)
  local version, build, buildDate, toc
  if GetBuildInfo then version, build, buildDate, toc = GetBuildInfo() end
  ns:Log("I", ("%s: %s %s (code %s) | WoW %s build %s (%s) interface %s project %s"):format(
    label, ns.title, tostring(ns.version), ns.BUILD, tostring(version), tostring(build), tostring(buildDate),
    tostring(toc), tostring(WOW_PROJECT_ID)))
  local first, second = UnitName("player")
  ns:Log("I", ("character %s %s | %s | realm '%s' / normalized '%s' | locale %s"):format(
    tostring(first), tostring(second or ""), tostring(UnitFactionGroup and UnitFactionGroup("player")),
    tostring(GetRealmName and GetRealmName()), tostring(GetNormalizedRealmName and GetNormalizedRealmName()),
    tostring(GetLocale and GetLocale())))
  ns:Log("I", "addons loaded: " .. table.concat(LoadedAddOns(), ", "))
  local unknown = {}
  for e in pairs(ns.unknownEvents) do unknown[#unknown + 1] = e end
  if #unknown > 0 then
    table.sort(unknown)
    ns:Log("W", "events this client doesn't have: " .. table.concat(unknown, ", "))
  end
end

local diagnostics = {}

-- Modules add a section to /hcraft diag: fn() writes lines with ns:Log("I", ...).
function ns:AddDiagnostic(name, fn)
  diagnostics[#diagnostics + 1] = { name = name, fn = fn }
end

function ns:Diagnostics()
  ns:Log("I", "----- diagnostics -----")
  LogSession("client")
  for _, d in ipairs(diagnostics) do ns.Call("diag " .. d.name, d.fn) end
  ns:Log("I", "----- end of diagnostics -----")
end

ns:On("ADDON_LOADED", function(_, name)
  if name == ADDON then Initialize() end
end)

ns:On("PLAYER_LOGIN", function()
  Initialize() -- in case ADDON_LOADED was missed
  LogSession("===== session start")
  ns:Fire("LOGIN")
end)

for _, event in ipairs({ "ADDON_ACTION_BLOCKED", "ADDON_ACTION_FORBIDDEN" }) do
  ns:On(event, function(_, addonName, func)
    if addonName == ADDON then ns:Log("W", event .. ": " .. tostring(func)) end
  end)
end

ns:On("LUA_WARNING", function(_, _, text)
  if type(text) == "string" and text:find(ADDON, 1, true) then ns:Log("W", "Lua warning: " .. text) end
end)

---------------------------------------------------------------------------
-- Slash commands
---------------------------------------------------------------------------
SLASH_HCRAFT1 = "/hcraft"
SLASH_HCRAFT2 = "/vcomm" -- the old command, kept so habits still work

local commands = {}
ns.commands = commands

function ns:AddCommand(name, help, fn)
  commands[name] = { help = help, fn = fn }
end

local function RunCommand(msg)
  msg = strtrim(msg or "")
  local cmd, rest = msg:match("^(%S+)%s*(.-)$")
  cmd = cmd and cmd:lower() or ""
  if cmd == "" then
    if ns.UI.MainWindow then ns.UI.MainWindow:Toggle() end
    return
  end
  local entry = commands[cmd]
  if entry then
    ns:Log("I", "/hcraft " .. msg)
    entry.fn(rest)
  else
    ns:Print(L["commands:"])
    print(L["  /hcraft - open or close the window"])
    local names = {}
    for name in pairs(commands) do names[#names + 1] = name end
    table.sort(names)
    for _, name in ipairs(names) do
      print(("  /hcraft %s - %s"):format(name, commands[name].help))
    end
  end
end

SlashCmdList.HCRAFT = function(msg) ns.Call("/hcraft", RunCommand, msg) end

ns:AddCommand("debug", L["toggle debug messages"], function()
  ns.db.settings.debug = not ns.db.settings.debug
  ns:Print("debug", ns.db.settings.debug and "on" or "off")
end)

ns:AddCommand("log", L["how big the log is; '/hcraft log clear' empties it"], function(rest)
  if rest == "clear" then
    for i = #logLines, 1, -1 do logLines[i] = nil end
    ns:Print(L["log cleared"])
    return
  end
  ns:Print((L["log: %d lines. /reload or /hcraft save writes it to disk."]):format(#logLines))
end)

ns:AddCommand("diag", L["write a diagnostics report to the log"], function()
  ns:Diagnostics()
  ns:Print(L["diagnostics written to the log. Type /hcraft save to write it to disk."])
end)

ns:AddCommand("save", L["write the log and saved data to disk now (reloads the UI)"], function()
  ns:Log("I", "reloading the UI to save")
  local reload = (C_UI and C_UI.Reload) or ReloadUI
  if reload then reload() end
end)
