-- Recipes sold for Merchant's Favor by the profession vendors at both camps (same list and prices).
-- Seed data: wow-professions.com "Merchant's Favor" guide (Nov 2026). Opening a recipe vendor in
-- game rescans the real list (prices, reputation gates, item IDs) and overrides this table.
-- Rule of thumb from the guides: 30/45 Favor = no reputation, 60/120 = Friendly, 90/180+ = Honored.
local _, ns = ...

local recipes = {}
ns.Data.Recipes = recipes

-- profession, recipe (without the "Recipe:/Plans:/Pattern:" prefix), required level, skill, Favor, reputation
local function R(prof, name, level, skill, cost, rep)
  recipes[#recipes + 1] = { prof = prof, name = name, level = level, skill = skill, cost = cost, rep = rep or "Neutral" }
end

-- Alchemy (Nina Surefire / Apothecary Durelle)
R("Alchemy", "Elixir of Lesser Spirit", 25, 65, 45)
R("Alchemy", "Lesser Mageblood Elixir", 25, 75, 45)
R("Alchemy", "Elixir of Lesser Intellect", 25, 95, 45)
R("Alchemy", "Lesser Cleric's Elixir", 25, 95, 45)
R("Alchemy", "Lesser Arcane Elixir", 25, 120, 45)
R("Alchemy", "Mender's Potion", 25, 130, 45)
R("Alchemy", "Spellblasting Potion", 25, 135, 45)
R("Alchemy", "Frenzy Potion", 25, 140, 45)
R("Alchemy", "Elixir of Greater Spirit", 55, 165, 120, "Friendly")
R("Alchemy", "Greater Mageblood Elixir", 55, 175, 120, "Friendly")
R("Alchemy", "Disorienting Smog Potion", nil, 180, 120, "Friendly")
R("Alchemy", "Greater Cleric's Elixir", 55, 195, 120, "Friendly")
R("Alchemy", "Elixir of Greater Fortitude", 55, 200, 120, "Friendly")
R("Alchemy", "Dragonfire Potion", 35, 245, 120, "Friendly")
R("Alchemy", "Elixir of the Phalanx", 55, 250, 180, "Honored")
R("Alchemy", "Caustic Smog Potion", 45, 265, 180, "Honored")
R("Alchemy", "Potion of Venomous Blood", 30, 275, 180, "Honored")
R("Alchemy", "Elixir of Cunning", 55, 275, 180, "Honored")
R("Alchemy", "Elixir of Ferocity", 55, 275, 180, "Honored")
R("Alchemy", "Elixir of Sages", 55, 275, 180, "Honored")
R("Alchemy", "Elixir of the Whale", 55, 275, 180, "Honored")
R("Alchemy", "Major Mender's Potion", 55, 280, 180, "Honored")
R("Alchemy", "Potion of Elemental Purging", 40, 280, 180, "Honored")
R("Alchemy", "Elixir of the Owl", 55, 280, 180, "Honored")
R("Alchemy", "Major Spellblasting Potion", 55, 285, 180, "Honored")
R("Alchemy", "Elixir of Nature Power", 55, 285, 180, "Honored")
R("Alchemy", "Elixir of Wicked Regeneration", 55, 285, 180, "Honored")
R("Alchemy", "Major Frenzy Potion", 55, 290, 240, "Honored")
R("Alchemy", "Elixir of the Grizzly", 55, 300, 240, "Honored")

-- Blacksmithing (Stondry Darkhammer / Gor'mak)
for _, set in ipairs({ { "Guard's", "Sentinel's" }, { "Veteran's", "Officer's" }, { "Acolyte's", "Prefect's" },
                       { "Protector's", "Warder's" }, { "Crusader's", "Justicar's" } }) do
  local low, high = set[1], set[2]
  R("Blacksmithing", low .. " Chain Belt", 12, 45, 30)
  R("Blacksmithing", low .. " Gloves", 15, 80, 30)
  R("Blacksmithing", low .. " Boots", 17, 85, 30)
  R("Blacksmithing", low .. " Silvered Chain Helm", 20, 95, 30)
  R("Blacksmithing", low .. " Silvered Chain Shirt", 22, 110, 30)
  R("Blacksmithing", low .. " Silvered Chain Leggings", 25, 125, 30)
  R("Blacksmithing", high .. " Gauntlet", 35, 175, 60, "Friendly")
  R("Blacksmithing", high .. " Pauldrons", 42, 210, 60, "Friendly")
  R("Blacksmithing", high .. " Wristguards", 45, 225, 90, "Honored")
  R("Blacksmithing", high .. " Sabatons", 47, 240, 90, "Honored")
  R("Blacksmithing", high .. " Waistguard", 50, 250, 90, "Honored")
end
R("Blacksmithing", "Thorium Cestus", 50, 250, 90, "Honored")
R("Blacksmithing", "Thorium Greatmace", 50, 250, 90, "Honored")
R("Blacksmithing", "Enriched Thorium Breastplate", 57, 300, 120, "Honored")
R("Blacksmithing", "Enriched Thorium Helm", 58, 300, 120, "Honored")
R("Blacksmithing", "Enriched Thorium Leggings", 58, 300, 120, "Honored")
R("Blacksmithing", "Legionite Glaive", 58, 300, 120, "Honored")

-- Enchanting (Alynsia / Beneris)
R("Enchanting", "Enchant Weapon - Insight", nil, 140, 45)
R("Enchanting", "Enchant Weapon - Recovery", nil, 140, 45)
R("Enchanting", "Enchant Weapon - Revelation", nil, 140, 45)
R("Enchanting", "Enchant Necklace - Agility", nil, 210, 120, "Friendly")
R("Enchanting", "Enchant Necklace - Deflection", nil, 210, 120, "Friendly")
R("Enchanting", "Enchant Necklace - Healing Power", nil, 210, 120, "Friendly")
R("Enchanting", "Enchant Necklace - Spell Power", nil, 210, 120, "Friendly")
R("Enchanting", "Enchant Necklace - Strength", nil, 210, 120, "Friendly")
R("Enchanting", "Enchant Chest - Absorption", nil, 220, 120, "Friendly")
R("Enchanting", "Enchant 2H Weapon - Mighty Healing Power", nil, 300, 240, "Honored")
R("Enchanting", "Enchant 2H Weapon - Mighty Spell Power", nil, 300, 240, "Honored")
R("Enchanting", "Enchant 2H Weapon - Spellblasting", nil, 300, 240, "Honored")
R("Enchanting", "Enchant Bracer - Greater Spellpower", nil, 300, 240, "Honored")
R("Enchanting", "Enchant Bracer - Superior Deflection", nil, 300, 240, "Honored")
R("Enchanting", "Enchant Bracer - Superior Intellect", nil, 300, 240, "Honored")
R("Enchanting", "Enchant Cloak - Agility", nil, 300, 240, "Honored")
R("Enchanting", "Enchant Gloves - Arcane Power", nil, 300, 240, "Honored")
R("Enchanting", "Enchant Gloves - Holy Power", nil, 300, 240, "Honored")
R("Enchanting", "Enchant Gloves - Natural Power", nil, 300, 240, "Honored")
R("Enchanting", "Enchant Gloves - Superior Strength", nil, 300, 240, "Honored")
R("Enchanting", "Enchant Off-Hand - Wisdom", nil, 300, 240, "Honored")
R("Enchanting", "Mystic Mushroom", 20, 130, 45)
R("Enchanting", "Polished Driftwood Icon", 20, 130, 45)
R("Enchanting", "Tenets of the Silver Hand", 20, 130, 45)
R("Enchanting", "Libram of Invocation", 40, 210, 120, "Friendly")
R("Enchanting", "Talons of Wrath", 40, 210, 120, "Friendly")
R("Enchanting", "Totem of Ancestral Protection", 40, 210, 120, "Friendly")
R("Enchanting", "Idol of the Dream", 55, 300, 240, "Honored")
R("Enchanting", "Libram of Holy Alacrity", 55, 300, 240, "Honored")
R("Enchanting", "Totem of Thunder", 60, 300, 240, "Honored")
R("Enchanting", "Glimmering Staff", 25, 140, 45)
R("Enchanting", "Orb of Mystic Insight", 25, 140, 45)
R("Enchanting", "Orb of Souls", 25, 140, 45)
R("Enchanting", "Soulstaff", 25, 140, 45)
R("Enchanting", "Dreamstaff", 45, 220, 120, "Friendly")
R("Enchanting", "Radiant Staff", 45, 220, 120, "Friendly")
R("Enchanting", "Truesilver Conduit", 45, 220, 120, "Friendly")
R("Enchanting", "Twisting Essence Jar", 45, 220, 120, "Friendly")
R("Enchanting", "Brilliant Wand", 55, 275, 180, "Honored")

-- Engineering (Fritz Fizzle / Fizzlefuse)
R("Engineering", "SAF-T Dynamite", 1, 25, 45)
R("Engineering", "SAF-T Tabs", 1, 25, 45)
R("Engineering", "SAF-T Copper Bomb", 1, 55, 45)
R("Engineering", "Satchel of Copper Bombs", 13, 85, 45)
R("Engineering", "EZ-Thro Wrap", 1, 100, 45)
R("Engineering", "EZ-Thro Copper Bomb XL", 1, 130, 45)
R("Engineering", "No Slip SAF-T Padding", 1, 145, 45)
R("Engineering", "Satchel of Bronze Bombs", 28, 165, 180, "Friendly")
R("Engineering", "Clanking Cord", 30, 175, 180, "Friendly")
R("Engineering", "Gizmo Girdle", 30, 175, 180, "Friendly")
R("Engineering", "Whimsical Waistwrap", 30, 175, 180, "Friendly")
R("Engineering", "SAF-T Bell", 1, 175, 180, "Friendly")
R("Engineering", "EZ-Thro Fireproof Fuse", 1, 190, 180, "Friendly")
R("Engineering", "Bent Goggles", 40, 200, 180, "Friendly")
R("Engineering", "Dented Goggles", 40, 200, 180, "Friendly")
R("Engineering", "Floppy Goggles", 40, 200, 180, "Friendly")
R("Engineering", "Stuckbutton Goggles", 40, 200, 180, "Friendly")
R("Engineering", "Emergency Field Cloak", 1, 225, 270, "Honored")
R("Engineering", "Compact Critter Carrier", 40, 225, 270, "Honored")
R("Engineering", "Satchel of Iron Bombs", 41, 230, 270, "Honored")
R("Engineering", "SAF-T Disposable Parachute", 1, 250, 270, "Honored")
R("Engineering", "Satchel of Dark Iron Bombs", 52, 285, 270, "Honored")
R("Engineering", "Gnomish Poultryizer", 60, 300, 360, "Honored")
R("Engineering", "Stealthman 52", 55, 300, 360, "Honored")
R("Engineering", "Ultralight Goblin Glider", nil, 300, 360, "Honored")
R("Engineering", "Ultrasafe Rechargeable Battery", 60, 300, 360, "Honored")

-- Leatherworking (Daniel Stitchsong / Pawani)
local function LWLow(prefix, legs)
  R("Leatherworking", prefix .. " Leather Belt", 12, 60, 30)
  R("Leatherworking", prefix .. " Leather Gloves", 15, 75, 30)
  R("Leatherworking", prefix .. " Leather Boots", 17, 85, 30)
  R("Leatherworking", prefix .. " Leather Hood", 20, 100, 30)
  R("Leatherworking", prefix .. " Leather Tunic", 22, 110, 30)
  R("Leatherworking", prefix .. " Leather " .. legs, 25, 125, 30)
end
local function LWHigh(prefix, material, items)
  for _, it in ipairs(items) do
    local slot, mat = it[1], it[2] or material
    local level, skill, cost, rep
    if slot == "Gloves" then level, skill, cost, rep = 35, 175, 60, "Friendly"
    elseif slot == "Shoulders" then level, skill, cost, rep = 42, 210, 60, "Friendly"
    elseif slot == "Bracers" then level, skill, cost, rep = 45, 225, 90, "Honored"
    elseif slot == "Boots" or slot == "Sabatons" then level, skill, cost, rep = 47, 235, 90, "Honored"
    else level, skill, cost, rep = 50, 250, 90, "Honored" end
    R("Leatherworking", prefix .. " " .. mat .. " " .. slot, level, skill, cost, rep)
  end
end
LWLow("Brawler's", "Legguards")
LWHigh("Prowler's", "Leather", { {"Gloves"}, {"Shoulders"}, {"Bracers"}, {"Boots"}, {"Waistguard"} })
LWHigh("Skulker's", "Leather", { {"Gloves"}, {"Shoulders"}, {"Bracers"}, {"Boots"}, {"Waistguard"} })
LWLow("Defender's", "Kilt")
LWHigh("Warden's", "Leather", { {"Gloves"}, {"Shoulders"}, {"Bracers"}, {"Boots"}, {"Waistguard"} })
LWLow("Trapper's", "Legguards")
LWHigh("Stalker's", "Mail", { {"Gloves", "Leather"}, {"Shoulders"}, {"Bracers"}, {"Sabatons"}, {"Belt"} })
LWLow("Totemic", "Leggings")
LWHigh("Skirmisher's", "Mail", { {"Gloves", "Leather"}, {"Shoulders"}, {"Bracers"}, {"Sabatons"}, {"Belt"} })
LWLow("Stormrider's", "Kilt")
LWHigh("Skycaller's", "Leather", { {"Gloves"}, {"Shoulders"}, {"Shoulders", "Mail"}, {"Bracers"}, {"Bracers", "Mail"},
                                   {"Boots"}, {"Sabatons", "Mail"}, {"Waistguard"}, {"Belt", "Mail"} })
LWLow("Wisdom's", "Leggings")
LWHigh("Mender's", "Leather", { {"Gloves"}, {"Shoulders"}, {"Shoulders", "Mail"}, {"Bracers"}, {"Bracers", "Mail"},
                                {"Boots"}, {"Sabatons", "Mail"}, {"Waistguard"}, {"Belt", "Mail"} })
R("Leatherworking", "Forceful Thick Armor Kit", 40, 185, 60, "Friendly")
R("Leatherworking", "Mystic Rugged Armor Kit", 50, 235, 90, "Honored")

-- Tailoring (Mivin Shadowweave / Jim'bek)
for _, set in ipairs({ { "Flame", "Fiery", "Netherflame" }, { "Silky", "Frothing", "Netherfroth" },
                       { "Pearly", "Golden", "Nethershine" }, { "Shadow", "Black", "Netherpearl" },
                       { "Shining", "Radiant", "Netherlight" }, { "Pristine", "Gilded", "Nethergeld" } }) do
  local low, high, nether = set[1], set[2], set[3]
  R("Tailoring", low .. " Boots", 12, 60, 30)
  R("Tailoring", low .. " Gloves", 15, 75, 30)
  R("Tailoring", low .. " Sash", 17, 85, 30)
  R("Tailoring", low .. " Circlet", 20, 100, 30)
  R("Tailoring", low .. " Gown", 22, 110, 30)
  R("Tailoring", low .. " Leggings", 25, 125, 30)
  if low ~= "Pristine" then -- the guide lists no Gilded Handwraps
    R("Tailoring", high .. " Handwraps", 35, 165, 60, "Friendly")
  end
  R("Tailoring", nether .. " Shoulders", 42, 195, 60, "Friendly")
  R("Tailoring", nether .. " Cuffs", 45, 205, 60, "Friendly")
  R("Tailoring", high .. " Waistcord", 47, 215, 60, "Friendly")
  R("Tailoring", high .. " Sandals", 50, 235, 90, "Honored")
end
R("Tailoring", "Mageweave Reagent Bag", nil, 190, 60, "Friendly")
R("Tailoring", "Runecloth Reagent Bag", nil, 215, 60, "Friendly")

-- Cooking (Kalsey Sanden / Aza'bek)
R("Cooking", "Venomous Smoothie", 1, 25, 30)
R("Cooking", "Slimy Smoothie", 5, 100, 30)
R("Cooking", "Mrrggl Smrrthle", 15, 125, 30)
R("Cooking", "Calcified Smoothie", 25, 180, 60, "Friendly")
R("Cooking", "Spicy Smoothie", 35, 200, 60, "Friendly")
R("Cooking", "Wicked Smoothie", 45, 250, 90, "Honored")
