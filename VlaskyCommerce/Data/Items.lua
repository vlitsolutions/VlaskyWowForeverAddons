-- Static item IDs. Classic materials keep their Classic Era IDs in Forever; the addon checks
-- them against item names at runtime (/vcomm validate) and learns anything missing in game.
local _, ns = ...

ns.Data.ItemIDs = {
  -- Ore
  ["Copper Ore"] = 2770, ["Tin Ore"] = 2771, ["Iron Ore"] = 2772, ["Silver Ore"] = 2775,
  ["Gold Ore"] = 2776, ["Mithril Ore"] = 3858, ["Truesilver Ore"] = 7911, ["Thorium Ore"] = 10620,
  ["Dark Iron Ore"] = 11370,
  -- Bars
  ["Copper Bar"] = 2840, ["Bronze Bar"] = 2841, ["Silver Bar"] = 2842, ["Iron Bar"] = 3575,
  ["Tin Bar"] = 3576, ["Gold Bar"] = 3577, ["Steel Bar"] = 3859, ["Mithril Bar"] = 3860,
  ["Truesilver Bar"] = 6037, ["Dark Iron Bar"] = 11371, ["Thorium Bar"] = 12359,
  -- Herbs
  ["Silverleaf"] = 765, ["Mageroyal"] = 785, ["Peacebloom"] = 2447, ["Earthroot"] = 2449,
  ["Briarthorn"] = 2450, ["Bruiseweed"] = 2453, ["Wild Steelbloom"] = 3355, ["Kingsblood"] = 3356,
  ["Liferoot"] = 3357, ["Khadgar's Whisker"] = 3358, ["Grave Moss"] = 3369, ["Fadeleaf"] = 3818,
  ["Wintersbite"] = 3819, ["Stranglekelp"] = 3820, ["Goldthorn"] = 3821, ["Firebloom"] = 4625,
  ["Purple Lotus"] = 8831, ["Arthas' Tears"] = 8836, ["Sungrass"] = 8838, ["Blindweed"] = 8839,
  ["Ghost Mushroom"] = 8845, ["Gromsblood"] = 8846, ["Dreamfoil"] = 13463, ["Golden Sansam"] = 13464,
  ["Mountain Silversage"] = 13465, ["Plaguebloom"] = 13466, ["Icecap"] = 13467,
  -- Cloth & bolts
  ["Linen Cloth"] = 2589, ["Wool Cloth"] = 2592, ["Silk Cloth"] = 4306, ["Mageweave Cloth"] = 4338,
  ["Runecloth"] = 14047, ["Bolt of Linen Cloth"] = 2996, ["Bolt of Woolen Cloth"] = 2997,
  ["Bolt of Silk Cloth"] = 4305, ["Bolt of Mageweave"] = 4339, ["Bolt of Runecloth"] = 14048,
  -- Leather & hides
  ["Light Leather"] = 2318, ["Medium Leather"] = 2319, ["Heavy Leather"] = 4234,
  ["Thick Leather"] = 4304, ["Rugged Leather"] = 8170, ["Cured Light Hide"] = 4231,
  ["Cured Medium Hide"] = 4233, ["Cured Heavy Hide"] = 4236, ["Cured Thick Hide"] = 8172,
  -- Engineering parts
  ["Handful of Copper Bolts"] = 4359, ["Copper Tube"] = 4361, ["Copper Modulator"] = 4363,
  ["Bronze Tube"] = 4371, ["Whirring Bronze Gizmo"] = 4375, ["Bronze Framework"] = 4382,
  ["Iron Strut"] = 4387, ["Gold Power Core"] = 10558, ["Mithril Tube"] = 10559,
  ["Unstable Trigger"] = 10560, ["Mithril Casing"] = 10561, ["Thorium Widget"] = 15994,
  ["Thorium Tube"] = 16000, ["Truesilver Transformer"] = 18631,
  -- Enchanting materials
  ["Strange Dust"] = 10940, ["Soul Dust"] = 11083, ["Vision Dust"] = 11137, ["Dream Dust"] = 11176,
  ["Greater Magic Essence"] = 10939, ["Greater Astral Essence"] = 11082,
  ["Greater Mystic Essence"] = 11135, ["Greater Nether Essence"] = 11175,
  ["Small Glimmering Shard"] = 10978, ["Large Glimmering Shard"] = 11084,
  ["Small Glowing Shard"] = 11138, ["Large Glowing Shard"] = 11139,
  ["Small Radiant Shard"] = 11177, ["Large Radiant Shard"] = 11178,
  ["Small Brilliant Shard"] = 14343, ["Large Brilliant Shard"] = 14344,

  -- Forever supply-faction items (IDs from Conquest Capped / outof.games)
  ["Waylaid Crate"] = 248549,
  ["Waylaid Crate: Apprentice Curiosities"] = 248685,
  ["Sealed Journeyman's Writ"] = 262888,
  ["Sealed Expert's Writ"] = 262889,
  ["Sealed Artisan's Writ"] = 262890,
  ["Forger's Quill"] = 262896,
  ["Forged Delivery Receipt"] = 262902,
  ["Notarized Shipping Container"] = 262917,
  ["Shipping Label"] = 280179,
}

ns.Data.SEALED_WRITS = {
  { tier = "J", itemID = 262888, rep = 75 },
  { tier = "E", itemID = 262889, rep = 125 },
  { tier = "A", itemID = 262890, rep = 200 },
}
