-- Vlasky Commerce: namespace, event dispatch, internal messages, saved variables.
local ADDON, ns = ...

ns.name = ADDON
ns.title = "Vlasky Commerce"
ns.Data = ns.Data or {}
ns.UI = ns.UI or {}

local GetMeta = (C_AddOns and C_AddOns.GetAddOnMetadata) or GetAddOnMetadata
ns.version = (GetMeta and GetMeta(ADDON, "Version")) or "dev"

-- Errors inside one handler must not stop the others (errors still reach BugSack).
local safecall = securecallfunction or function(fn, ...) return fn(...) end
ns.safecall = safecall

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
    if fn then safecall(fn, event, ...) end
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
    if fn then safecall(fn, message, ...) end
  end
end

---------------------------------------------------------------------------
-- Output
---------------------------------------------------------------------------
local PREFIX = "|cff33ff99Vlasky Commerce|r:"

function ns:Print(...)
  print(PREFIX, ...)
end

function ns:Debug(...)
  if ns.db and ns.db.settings and ns.db.settings.debug then
    print("|cff888888[VC debug]|r", ...)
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
    includeRecipeCost = true,  -- add the recipe price to writ costs when the recipe isn't known
    includeWritCost = true,    -- add the writ price to writ costs when you don't own the writ
    debug = false,
  },
  items = {},        -- learned item IDs: [name] = itemID
  writs = {},        -- learned writ data: [writItemID] = { name, questID, npc, zone, rep = {sum,n}, coin = {sum,n}, pouch }
  writNames = {},    -- [writItemID] = required item name (resolved from item info)
  pouches = {},      -- [coinPouchItemID] = writ tier ("J", "E", "A")
  coin = {},         -- [tier] = { sum = copper, n = count } observed coin pouch money
  vendors = {},      -- [side][profession] = { t = time, npc = name, items = { [itemID] = {...} } }
  prices = {},       -- [houseKey][itemID] = price record (see Pricing.lua)
  lastFullScan = {}, -- [houseKey] = time()
  factionIDs = {},   -- [side] = factionID found on this client
  recipeKnown = {},  -- [characterKey][recipeItemID] = true (from tooltips)
}

local CHAR_DEFAULTS = {
  turnins = {},     -- [writItemID] = server time of the last turn-in
  repLog = {},      -- { {t = time, amount = n} } reputation gains, today only
  pouchQueue = {},  -- writ tiers of coin pouches not opened yet, oldest first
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

local initialized = false

local function Initialize()
  if initialized then return end
  initialized = true

  VlaskyCommerceDB = MergeDefaults(type(VlaskyCommerceDB) == "table" and VlaskyCommerceDB or {}, GLOBAL_DEFAULTS)
  VlaskyCommerceCharDB = MergeDefaults(type(VlaskyCommerceCharDB) == "table" and VlaskyCommerceCharDB or {}, CHAR_DEFAULTS)
  ns.db = VlaskyCommerceDB
  ns.char = VlaskyCommerceCharDB

  ns:Fire("DB_READY")
end

ns:On("ADDON_LOADED", function(_, name)
  if name == ADDON then Initialize() end
end)

ns:On("PLAYER_LOGIN", function()
  Initialize() -- in case ADDON_LOADED was missed
  ns:Fire("LOGIN")
end)

---------------------------------------------------------------------------
-- Slash commands
---------------------------------------------------------------------------
SLASH_VLASKYCOMMERCE1 = "/vcomm"
SLASH_VLASKYCOMMERCE2 = "/vlaskycommerce"

local commands = {}
ns.commands = commands

function ns:AddCommand(name, help, fn)
  commands[name] = { help = help, fn = fn }
end

SlashCmdList.VLASKYCOMMERCE = function(msg)
  msg = strtrim(msg or "")
  local cmd, rest = msg:match("^(%S+)%s*(.-)$")
  cmd = cmd and cmd:lower() or ""
  if cmd == "" then
    if ns.UI.MainWindow then ns.UI.MainWindow:Toggle() end
    return
  end
  local entry = commands[cmd]
  if entry then
    entry.fn(rest)
  else
    ns:Print("commands:")
    print("  /vcomm - open or close the window")
    local names = {}
    for name in pairs(commands) do names[#names + 1] = name end
    table.sort(names)
    for _, name in ipairs(names) do
      print(("  /vcomm %s - %s"):format(name, commands[name].help))
    end
  end
end

ns:AddCommand("debug", "toggle debug messages", function()
  ns.db.settings.debug = not ns.db.settings.debug
  ns:Print("debug", ns.db.settings.debug and "on" or "off")
end)
