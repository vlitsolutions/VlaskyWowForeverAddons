-- The two supply factions. They work the same way; names, camps and NPCs differ per side.
-- Sources: Method.gg, Conquest Capped and wow-professions.com WoW: Forever guides (Nov 2026).
local _, ns = ...

ns.Data.MERCHANTS_FAVOR_CURRENCY = 3402

ns.Data.Factions = {
  Alliance = {
    side = "Alliance",
    name = "Azeroth Commerce Authority",
    short = "ACA",
    -- Faction IDs: 2586 seen in game, 2587 from Wowhead (the reputation the Horde supply quests
    -- give). HCraft still checks them by name at runtime.
    factionIDs = { 2586 },
    camp = "Three Corners, Redridge Mountains",
    mapID = 1433, x = 9.6, y = 71.0,
    crateNPC = "Marcy Baker", -- also gives the one-time supply quests below
    labelQuest = 98247, -- Shipping Label: the one-time 2,000 reputation
    -- the one-time quests after it (December 8, 2026; IDs from Wowhead's quest data, Dec 10)
    hiredQuest = 100360,   -- You're Hired!: 3 more stocked crates
    specialQuest = 100362, -- Special Deliveries: 3 writs
    officer = "Tamelyn Aldridge",
    scribe = "Dianne Softstep", -- Uncertified Scribe: Forged Delivery Receipt at Friendly
    mountVendor = "Huey Sunnydale",
    vendors = {
      Alchemy = "Nina Surefire",
      Blacksmithing = "Stondry Darkhammer",
      Enchanting = "Alynsia",
      Engineering = "Fritz Fizzle",
      Leatherworking = "Daniel Stitchsong",
      Tailoring = "Mivin Shadowweave",
      Cooking = "Kalsey Sanden",
    },
    tabard = "Azeroth Commerce Authority Tabard",
  },
  Horde = {
    side = "Horde",
    name = "Durotar Supply and Logistics",
    short = "DSL",
    factionIDs = { 2587 },
    camp = "West of the Crossroads, The Barrens",
    mapID = 1413, x = 50.0, y = 29.2,
    crateNPC = "Dokimi",
    labelQuest = 98248,
    hiredQuest = 100361, specialQuest = 100363,
    officer = "Gishah",
    scribe = "Kurvelk Shadowhoof", -- Uncertified Scribe
    mountVendor = "Okamache",
    vendors = {
      Alchemy = "Apothecary Durelle",
      Blacksmithing = "Gor'mak",
      Enchanting = "Beneris",
      Engineering = "Fizzlefuse",
      Leatherworking = "Pawani",
      Tailoring = "Jim'bek",
      Cooking = "Aza'bek",
    },
    tabard = "Durotar Supply and Logistics Tabard",
  },
}

-- Reputation needed per rank (Neutral 0 -> Friendly 3000 -> Honored 9000 -> Revered 21000 -> Exalted 42000)
ns.Data.STANDINGS = { "Hated", "Hostile", "Unfriendly", "Neutral", "Friendly", "Honored", "Revered", "Exalted" }
ns.Data.STANDING_INDEX = {}
for i, name in ipairs(ns.Data.STANDINGS) do ns.Data.STANDING_INDEX[name] = i end

-- Rewards bought with Merchant's Favor (same at both camps)
ns.Data.FavorRewards = {
  { name = "Reins of the Pack Kodo", kind = "Mount", rep = "Exalted", cost = 6000 },
  { name = "Faction tabard", kind = "Tabard", rep = "Exalted", cost = 200 },
  { name = "Packmule Treat", kind = "Pet", rep = "Revered", cost = 1500 },
  { name = "Advertising License Application", kind = "Toy", rep = "Honored", cost = 1200 },
  { name = "Profession Certification", kind = "Title (300 skill)", rep = "Neutral", cost = 1000 },
  { name = "Forged Delivery Receipt", kind = "Turns an empty crate into 50 rep", rep = "Friendly", cost = 15 },
  { name = "Forger's Quill", kind = "Rewrites a writ into another of its tier", rep = "Honored", cost = 15 },
}

-- Supply-camp items HCraft counts in your bags (IDs from Wowhead, Nov 2026).
--   receipt:   Forged Delivery Receipt. Use it on any empty Waylaid Crate to get a container.
--   container: Notarized Shipping Container, handed to the crate officer for reputation.
--   quill:     Forger's Quill. Rewrites a Craftsman's Writ into another random one of its tier.
--   labels:    Shipping Label, one per side, from your first crate: a one-time quest for
--              2,000 reputation and 50 Favor.
-- Then two more one-time quests from the crate officer (hotfixes of December 8, 2026):
--   hired:     "You're Hired!": turn in 3 more stocked Waylaid Crates. 3,000 reputation,
--              25 Favor and a Sealed Journeyman's Writ.
--   special:   "Special Deliveries": fulfill 3 Craftsman's Writs (writs delivered since the
--              hotfixes count before you take it). 4,000 reputation, 30 Favor and a sealed writ
--              of the tier you choose.
ns.Data.SUPPLY = {
  receipt = 262902, container = 262917, quill = 262896, labels = { 280179, 280180 },
  receiptFavor = 15, receiptRep = 50, quillFavor = 15, labelRep = 2000, labelFavor = 50,
  hiredRep = 3000, hiredFavor = 25, hiredNeed = 3,
  specialRep = 4000, specialFavor = 30, specialNeed = 3,
  -- English quest titles: a fallback for recognising the quests on English clients
  titles = { hired = "You're Hired!", special = "Special Deliveries" },
}

ns.Data.PROFESSIONS = { "Alchemy", "Blacksmithing", "Enchanting", "Engineering", "Leatherworking", "Tailoring", "Cooking" }

-- Recipe item name prefix per profession ("Recipe: Elixir of Wisdom", "Plans: Golden Rod", ...)
ns.Data.RECIPE_PREFIX = {
  Alchemy = "Recipe: ",
  Blacksmithing = "Plans: ",
  Enchanting = "Formula: ",
  Engineering = "Schematic: ",
  Leatherworking = "Pattern: ",
  Tailoring = "Pattern: ",
  Cooking = "Recipe: ",
}
