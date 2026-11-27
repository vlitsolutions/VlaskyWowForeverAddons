-- The two supply factions. They work the same way; names, camps and NPCs differ per side.
-- Sources: Method.gg, Conquest Capped and wow-professions.com WoW: Forever guides (Nov 2026).
local _, ns = ...

ns.Data.MERCHANTS_FAVOR_CURRENCY = 3402

ns.Data.Factions = {
  Alliance = {
    side = "Alliance",
    name = "Azeroth Commerce Authority",
    short = "ACA",
    -- Faction IDs are looked up by name at runtime; these are only first guesses.
    factionIDs = { 2586 },
    camp = "Three Corners, Redridge Mountains",
    mapID = 1433, x = 9.6, y = 71.0,
    crateNPC = "Marcy Baker",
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
