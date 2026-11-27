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

---------------------------------------------------------------------------
-- Built in from an in-game scan (tools/bake_saved_data.py), so the Recipes tab is exact without
-- visiting the vendors. Your own vendor scan, recipe tooltips and profession windows still
-- replace these in game.
--   RecipeVendorScan[profession] = { t, npc, side, items = { { itemID, fullName, name, cost, rep, skill }, ... } }
--   RecipeDetails["Profession:Recipe"] = { recipeID, spellID, created, createdName, count,
--     reagents = { { id, name, n }, ... }, src = "schematic" | "tradeskill" | "tooltip", enchant }
---------------------------------------------------------------------------
-- BEGIN GENERATED (tools/bake_saved_data.py)
-- 2026-11-28: 330 vendor items, 45 recipe details, client build 71139. Don't edit by hand: re-run the script.
ns.Data.RecipeBuild = "71139"
ns.Data.RecipeVendorScan = {
  ["Alchemy"] = { t = 1795799885, npc = "Nina Surefire", side = "Alliance", items = {
    { cost = 45, fullName = "Recipe: Elixir of Lesser Spirit", itemID = 250381, name = "Elixir of Lesser Spirit", skill = 65 },
    { cost = 45, fullName = "Recipe: Lesser Cleric's Elixir", itemID = 250367, name = "Lesser Cleric's Elixir", skill = 95 },
    { cost = 45, fullName = "Recipe: Elixir of Lesser Intellect", itemID = 250388, name = "Elixir of Lesser Intellect", skill = 95 },
    { cost = 45, fullName = "Recipe: Lesser Arcane Elixir", itemID = 250378, name = "Lesser Arcane Elixir", skill = 120 },
    { cost = 45, fullName = "Recipe: Mender's Potion", itemID = 250990, name = "Mender's Potion", skill = 130 },
    { cost = 45, fullName = "Recipe: Spellblasting Potion", itemID = 250978, name = "Spellblasting Potion", skill = 135 },
    { cost = 45, fullName = "Recipe: Lesser Mageblood Elixir", itemID = 250376, name = "Lesser Mageblood Elixir", skill = 75 },
    { cost = 45, fullName = "Recipe: Frenzy Potion", itemID = 250984, name = "Frenzy Potion", skill = 140 },
    { cost = 120, fullName = "Recipe: Elixir of Greater Spirit", itemID = 250383, name = "Elixir of Greater Spirit", skill = 165 },
    { cost = 120, fullName = "Recipe: Greater Mageblood Elixir", itemID = 250377, name = "Greater Mageblood Elixir", skill = 175 },
    { cost = 120, fullName = "Recipe: Dragonfire Potion", itemID = 250997, name = "Dragonfire Potion", skill = 245 },
    { cost = 120, fullName = "Recipe: Greater Cleric's Elixir", itemID = 250369, name = "Greater Cleric's Elixir", skill = 195 },
    { cost = 120, fullName = "Recipe: Elixir of Greater Fortitude", itemID = 250371, name = "Elixir of Greater Fortitude", skill = 200 },
    { cost = 180, fullName = "Recipe: Elixir of the Owl", itemID = 250373, name = "Elixir of the Owl", skill = 280 },
    { cost = 180, fullName = "Recipe: Major Mender's Potion", itemID = 250993, name = "Major Mender's Potion", skill = 280 },
    { cost = 180, fullName = "Recipe: Potion of Elemental Purging", itemID = 250998, name = "Potion of Elemental Purging", skill = 280 },
    { cost = 180, fullName = "Recipe: Elixir of Wicked Regeneration", itemID = 250372, name = "Elixir of Wicked Regeneration", skill = 285 },
    { cost = 180, fullName = "Recipe: Elixir of Nature Power", itemID = 250379, name = "Elixir of Nature Power", skill = 285 },
    { cost = 180, fullName = "Recipe: Major Spellblasting Potion", itemID = 250981, name = "Major Spellblasting Potion", skill = 285 },
    { cost = 180, fullName = "Recipe: Potion of Venomous Blood", itemID = 250994, name = "Potion of Venomous Blood", skill = 275 },
    { cost = 180, fullName = "Recipe: Elixir of the Phalanx", itemID = 250365, name = "Elixir of the Phalanx", skill = 250 },
    { cost = 180, fullName = "Recipe: Caustic Smog Potion", itemID = 250995, name = "Caustic Smog Potion", skill = 265 },
    { cost = 180, fullName = "Recipe: Elixir of Cunning", itemID = 250364, name = "Elixir of Cunning", skill = 275 },
    { cost = 180, fullName = "Recipe: Elixir of Sages", itemID = 250374, name = "Elixir of Sages", skill = 275 },
    { cost = 180, fullName = "Recipe: Elixir of the Whale", itemID = 250384, name = "Elixir of the Whale", skill = 275 },
    { cost = 180, fullName = "Recipe: Elixir of Ferocity", itemID = 250386, name = "Elixir of Ferocity", skill = 275 },
    { cost = 240, fullName = "Recipe: Major Frenzy Potion", itemID = 250987, name = "Major Frenzy Potion", skill = 290 },
    { cost = 240, fullName = "Recipe: Elixir of the Grizzly", itemID = 250387, name = "Elixir of the Grizzly", skill = 300 },
    { cost = 1000, fullName = "Alchemy Certification", itemID = 271621, name = "Alchemy Certification", skill = 300 },
  } },
  ["Blacksmithing"] = { t = 1795799877, npc = "Stondry Darkhammer", side = "Alliance", items = {
    { cost = 30, fullName = "Plans: Guard's Chain Belt", itemID = 251366, name = "Guard's Chain Belt", skill = 45 },
    { cost = 30, fullName = "Plans: Protector's Chain Belt", itemID = 251367, name = "Protector's Chain Belt", skill = 45 },
    { cost = 30, fullName = "Plans: Crusader's Chain Belt", itemID = 251369, name = "Crusader's Chain Belt", skill = 45 },
    { cost = 30, fullName = "Plans: Acolyte's Chain Belt", itemID = 251368, name = "Acolyte's Chain Belt", skill = 45 },
    { cost = 30, fullName = "Plans: Veteran's Chain Belt", itemID = 251365, name = "Veteran's Chain Belt", skill = 45 },
    { cost = 30, fullName = "Plans: Acolyte's Gloves", itemID = 251363, name = "Acolyte's Gloves", skill = 80 },
    { cost = 30, fullName = "Plans: Veteran's Silvered Chain Leggings", itemID = 251375, name = "Veteran's Silvered Chain Leggings", skill = 125 },
    { cost = 30, fullName = "Plans: Guard's Gloves", itemID = 251361, name = "Guard's Gloves", skill = 80 },
    { cost = 30, fullName = "Plans: Protector's Gloves", itemID = 251362, name = "Protector's Gloves", skill = 80 },
    { cost = 30, fullName = "Plans: Veteran's Gloves", itemID = 251360, name = "Veteran's Gloves", skill = 80 },
    { cost = 30, fullName = "Plans: Acolyte's Boots", itemID = 251358, name = "Acolyte's Boots", skill = 85 },
    { cost = 30, fullName = "Plans: Crusader's Boots", itemID = 251359, name = "Crusader's Boots", skill = 85 },
    { cost = 30, fullName = "Plans: Guard's Boots", itemID = 251356, name = "Guard's Boots", skill = 85 },
    { cost = 30, fullName = "Plans: Protector's Boots", itemID = 251357, name = "Protector's Boots", skill = 85 },
    { cost = 30, fullName = "Plans: Veteran's Boots", itemID = 251355, name = "Veteran's Boots", skill = 85 },
    { cost = 30, fullName = "Plans: Acolyte's Silvered Chain Helm", itemID = 251383, name = "Acolyte's Silvered Chain Helm", skill = 95 },
    { cost = 30, fullName = "Plans: Crusader's Silvered Chain Helm", itemID = 251384, name = "Crusader's Silvered Chain Helm", skill = 95 },
    { cost = 30, fullName = "Plans: Guard's Silvered Chain Helm", itemID = 251381, name = "Guard's Silvered Chain Helm", skill = 95 },
    { cost = 30, fullName = "Plans: Protector's Silvered Chain Helm", itemID = 251382, name = "Protector's Silvered Chain Helm", skill = 95 },
    { cost = 30, fullName = "Plans: Veteran's Silvered Chain Helm", itemID = 251380, name = "Veteran's Silvered Chain Helm", skill = 95 },
    { cost = 30, fullName = "Plans: Acolyte's Silvered Chain Shirt", itemID = 251373, name = "Acolyte's Silvered Chain Shirt", skill = 110 },
    { cost = 30, fullName = "Plans: Crusader's Silvered Chain Shirt", itemID = 251374, name = "Crusader's Silvered Chain Shirt", skill = 110 },
    { cost = 30, fullName = "Plans: Guard's Silvered Chain Shirt", itemID = 251371, name = "Guard's Silvered Chain Shirt", skill = 110 },
    { cost = 30, fullName = "Plans: Protector's Silvered Chain Shirt", itemID = 251372, name = "Protector's Silvered Chain Shirt", skill = 110 },
    { cost = 30, fullName = "Plans: Veteran's Silvered Chain Shirt", itemID = 251370, name = "Veteran's Silvered Chain Shirt", skill = 110 },
    { cost = 30, fullName = "Plans: Acolyte's Silvered Chain Leggings", itemID = 251378, name = "Acolyte's Silvered Chain Leggings", skill = 125 },
    { cost = 30, fullName = "Plans: Crusader's Silvered Chain Leggings", itemID = 251379, name = "Crusader's Silvered Chain Leggings", skill = 125 },
    { cost = 30, fullName = "Plans: Guard's Silvered Chain Leggings", itemID = 251376, name = "Guard's Silvered Chain Leggings", skill = 125 },
    { cost = 30, fullName = "Plans: Protector's Silvered Chain Leggings", itemID = 251377, name = "Protector's Silvered Chain Leggings", skill = 125 },
    { cost = 30, fullName = "Plans: Crusader's Gloves", itemID = 251364, name = "Crusader's Gloves", skill = 80 },
    { cost = 30, fullName = "Plans: Cracked Blacksmith Hammer", itemID = 285289, name = "Cracked Blacksmith Hammer", skill = 110 },
    { cost = 60, fullName = "Plans: Justicar's Gauntlet", itemID = 251422, name = "Justicar's Gauntlet", skill = 175 },
    { cost = 60, fullName = "Plans: Officer's Gauntlet", itemID = 251418, name = "Officer's Gauntlet", skill = 175 },
    { cost = 60, fullName = "Plans: Prefect's Gauntlet", itemID = 251421, name = "Prefect's Gauntlet", skill = 175 },
    { cost = 60, fullName = "Plans: Sentinel's Gauntlet", itemID = 251419, name = "Sentinel's Gauntlet", skill = 175 },
    { cost = 60, fullName = "Plans: Warder's Pauldrons", itemID = 251430, name = "Warder's Pauldrons", skill = 210 },
    { cost = 60, fullName = "Plans: Justicar's Pauldrons", itemID = 251432, name = "Justicar's Pauldrons", skill = 210 },
    { cost = 60, fullName = "Plans: Officer's Pauldrons", itemID = 251428, name = "Officer's Pauldrons", skill = 210 },
    { cost = 60, fullName = "Plans: Prefect's Pauldrons", itemID = 251431, name = "Prefect's Pauldrons", skill = 210 },
    { cost = 60, fullName = "Plans: Sentinel's Pauldrons", itemID = 251429, name = "Sentinel's Pauldrons", skill = 210 },
    { cost = 60, fullName = "Plans: Warder's Gauntlet", itemID = 251420, name = "Warder's Gauntlet", skill = 175 },
    { cost = 60, fullName = "Plans: Mithril Blacksmith Hammer", itemID = 285290, name = "Mithril Blacksmith Hammer", skill = 195 },
    { cost = 90, fullName = "Plans: Justicar's Wristguards", itemID = 251437, name = "Justicar's Wristguards", skill = 225 },
    { cost = 90, fullName = "Plans: Warder's Waistguard", itemID = 251425, name = "Warder's Waistguard", skill = 250 },
    { cost = 90, fullName = "Plans: Prefect's Wristguard", itemID = 251436, name = "Prefect's Wristguard", skill = 225 },
    { cost = 90, fullName = "Plans: Sentinel's Wristguard", itemID = 251434, name = "Sentinel's Wristguard", skill = 225 },
    { cost = 90, fullName = "Plans: Warder's Wristguard", itemID = 251435, name = "Warder's Wristguard", skill = 225 },
    { cost = 90, fullName = "Plans: Justicar's Sabatons", itemID = 251417, name = "Justicar's Sabatons", skill = 240 },
    { cost = 90, fullName = "Plans: Officer's Sabatons", itemID = 251413, name = "Officer's Sabatons", skill = 240 },
    { cost = 90, fullName = "Plans: Prefect's Sabatons", itemID = 251416, name = "Prefect's Sabatons", skill = 240 },
    { cost = 90, fullName = "Plans: Sentinel's Sabatons", itemID = 251414, name = "Sentinel's Sabatons", skill = 240 },
    { cost = 90, fullName = "Plans: Warder's Sabatons", itemID = 251415, name = "Warder's Sabatons", skill = 240 },
    { cost = 90, fullName = "Plans: Justicar's Waistguard", itemID = 251427, name = "Justicar's Waistguard", skill = 250 },
    { cost = 90, fullName = "Plans: Officer's Waistguard", itemID = 251423, name = "Officer's Waistguard", skill = 250 },
    { cost = 90, fullName = "Plans: Prefect's Waistguard", itemID = 251426, name = "Prefect's Waistguard", skill = 250 },
    { cost = 90, fullName = "Plans: Sentinel's Waistguard", itemID = 251424, name = "Sentinel's Waistguard", skill = 250 },
    { cost = 90, fullName = "Plans: Thorium Cestus", itemID = 251466, name = "Thorium Cestus", skill = 250 },
    { cost = 90, fullName = "Plans: Thorium Greatmace", itemID = 251465, name = "Thorium Greatmace", skill = 250 },
    { cost = 90, fullName = "Plans: Officer's Wristguard", itemID = 251433, name = "Officer's Wristguard", skill = 225 },
    { cost = 90, fullName = "Plans: Arcanite Blacksmith Hammer", itemID = 285291, name = "Arcanite Blacksmith Hammer", skill = 270 },
    { cost = 120, fullName = "Plans: Enriched Thorium Breastplate", itemID = 251447, name = "Enriched Thorium Breastplate", skill = 300 },
    { cost = 120, fullName = "Plans: Enriched Thorium Helm", itemID = 251449, name = "Enriched Thorium Helm", skill = 300 },
    { cost = 120, fullName = "Plans: Enriched Thorium Leggings", itemID = 251448, name = "Enriched Thorium Leggings", skill = 300 },
    { cost = 120, fullName = "Plans: Legionite Glaive", itemID = 251471, name = "Legionite Glaive", skill = 300 },
    { cost = 1000, fullName = "Blacksmithing Certification", itemID = 271622, name = "Blacksmithing Certification", skill = 300 },
  } },
  ["Cooking"] = { t = 1795799882, npc = "Kalsey Sanden", side = "Alliance", items = {
    { cost = 30, fullName = "Recipe: Venomous Smoothie", itemID = 249885, name = "Venomous Smoothie", skill = 25 },
    { cost = 30, fullName = "Recipe: Mrrggl Smrrthle", itemID = 249887, name = "Mrrggl Smrrthle", skill = 125 },
    { cost = 30, fullName = "Recipe: Slimy Smoothie", itemID = 249886, name = "Slimy Smoothie", skill = 100 },
    { cost = 60, fullName = "Recipe: Spicy Smoothie", itemID = 249889, name = "Spicy Smoothie", skill = 200 },
    { cost = 60, fullName = "Recipe: Calcified Smoothie", itemID = 249888, name = "Calcified Smoothie", skill = 180 },
    { cost = 90, fullName = "Recipe: Wicked Smoothie", itemID = 249890, name = "Wicked Smoothie", skill = 250 },
    { fullName = "Refreshing Spring Water", itemID = 159, name = "Refreshing Spring Water" },
    { fullName = "Mild Spices", itemID = 2678, name = "Mild Spices" },
    { fullName = "Hot Spices", itemID = 2692, name = "Hot Spices" },
    { fullName = "Soothing Spices", itemID = 3713, name = "Soothing Spices" },
    { fullName = "Simple Flour", itemID = 10284, name = "Simple Flour" },
    { fullName = "Flint and Tinder", itemID = 4471, name = "Flint and Tinder" },
    { fullName = "Simple Wood", itemID = 4470, name = "Simple Wood" },
    { fullName = "Star Wood", itemID = 11291, name = "Star Wood" },
    { fullName = "Thick Logs", itemID = 272941, name = "Thick Logs" },
    { fullName = "Recipe: Smoked Sagefish", itemID = 21099, name = "Smoked Sagefish", skill = 80 },
    { fullName = "Recipe: Sagefish Delight", itemID = 21219, name = "Sagefish Delight", skill = 175 },
    { fullName = "Shiny Red Apple", itemID = 4536, name = "Shiny Red Apple" },
  } },
  ["Enchanting"] = { t = 1795799889, npc = "Alynsia", side = "Alliance", items = {
    { cost = 45, fullName = "Formula: Soulstaff", itemID = 249483, name = "Soulstaff", skill = 140 },
    { cost = 45, fullName = "Formula: Orb of Souls", itemID = 249485, name = "Orb of Souls", skill = 140 },
    { cost = 45, fullName = "Formula: Orb of Mystic Insight", itemID = 249484, name = "Orb of Mystic Insight", skill = 140 },
    { cost = 45, fullName = "Formula: Glimmering Staff", itemID = 249482, name = "Glimmering Staff", skill = 140 },
    { cost = 45, fullName = "Formula: Mystic Mushroom", itemID = 249476, name = "Mystic Mushroom", skill = 130 },
    { cost = 45, fullName = "Formula: Polished Driftwood Icon", itemID = 249478, name = "Polished Driftwood Icon", skill = 130 },
    { cost = 45, fullName = "Formula: Tenets of the Silver Hand", itemID = 249477, name = "Tenets of the Silver Hand", skill = 130 },
    { cost = 45, fullName = "Formula: Enchant Weapon - Insight", itemID = 249479, name = "Enchant Weapon - Insight", skill = 140 },
    { cost = 45, fullName = "Formula: Enchant Weapon - Recovery", itemID = 249480, name = "Enchant Weapon - Recovery", skill = 140 },
    { cost = 45, fullName = "Formula: Enchant Weapon - Revelation", itemID = 249481, name = "Enchant Weapon - Revelation", skill = 140 },
    { cost = 120, fullName = "Formula: Twisting Essence Jar", itemID = 249509, name = "Twisting Essence Jar", skill = 220 },
    { cost = 120, fullName = "Formula: Enchant Necklace - Healing Power", itemID = 249503, name = "Enchant Necklace - Healing Power", skill = 210 },
    { cost = 120, fullName = "Formula: Enchant Necklace - Spell Power", itemID = 249502, name = "Enchant Necklace - Spell Power", skill = 210 },
    { cost = 120, fullName = "Formula: Enchant Necklace - Strength", itemID = 249496, name = "Enchant Necklace - Strength", skill = 210 },
    { cost = 120, fullName = "Formula: Libram of Invocation", itemID = 249494, name = "Libram of Invocation", skill = 210 },
    { cost = 120, fullName = "Formula: Talons of Wrath", itemID = 249493, name = "Talons of Wrath", skill = 210 },
    { cost = 120, fullName = "Formula: Totem of Ancestral Protection", itemID = 249495, name = "Totem of Ancestral Protection", skill = 210 },
    { cost = 120, fullName = "Formula: Enchant Chest - Absorption", itemID = 249510, name = "Enchant Chest - Absorption", skill = 220 },
    { cost = 120, fullName = "Formula: Radiant Staff", itemID = 249506, name = "Radiant Staff", skill = 220 },
    { cost = 120, fullName = "Formula: Dreamstaff", itemID = 249507, name = "Dreamstaff", skill = 220 },
    { cost = 120, fullName = "Formula: Truesilver Conduit", itemID = 249508, name = "Truesilver Conduit", skill = 220 },
    { cost = 120, fullName = "Formula: Enchant Necklace - Agility", itemID = 249504, name = "Enchant Necklace - Agility", skill = 210 },
    { cost = 120, fullName = "Formula: Enchant Necklace - Deflection", itemID = 249505, name = "Enchant Necklace - Deflection", skill = 210 },
    { cost = 180, fullName = "Formula: Brilliant Wand", itemID = 249537, name = "Brilliant Wand", skill = 275 },
    { cost = 180, fullName = "Formula: Enchant Boots - Speed", itemID = 289560, name = "Enchant Boots - Speed", skill = 280 },
    { cost = 240, fullName = "Formula: Enchant 2H Weapon - Spellblasting", itemID = 274394, name = "Enchant 2H Weapon - Spellblasting", skill = 300 },
    { cost = 240, fullName = "Formula: Enchant Bracer - Greater Spellpower", itemID = 274401, name = "Enchant Bracer - Greater Spellpower", skill = 300 },
    { cost = 240, fullName = "Formula: Enchant Cloak - Agility", itemID = 274399, name = "Enchant Cloak - Agility", skill = 300 },
    { cost = 240, fullName = "Formula: Enchant Gloves - Superior Strength", itemID = 274398, name = "Enchant Gloves - Superior Strength", skill = 300 },
    { cost = 240, fullName = "Formula: Enchant Off Hand - Wisdom", itemID = 274393, name = "Enchant Off Hand - Wisdom", skill = 300 },
    { cost = 240, fullName = "Formula: Enchant 2H Weapon - Mighty Healing Power", itemID = 249526, name = "Enchant 2H Weapon - Mighty Healing Power", skill = 300 },
    { cost = 240, fullName = "Formula: Enchant 2H Weapon - Mighty Spell Power", itemID = 249525, name = "Enchant 2H Weapon - Mighty Spell Power", skill = 300 },
    { cost = 240, fullName = "Formula: Totem of Thunder", itemID = 249532, name = "Totem of Thunder", skill = 300 },
    { cost = 240, fullName = "Formula: Libram of Holy Alacrity", itemID = 249530, name = "Libram of Holy Alacrity", skill = 300 },
    { cost = 240, fullName = "Formula: Idol of the Dream", itemID = 249529, name = "Idol of the Dream", skill = 300 },
    { cost = 240, fullName = "Formula: Enchant Gloves - Natural Power", itemID = 249535, name = "Enchant Gloves - Natural Power", skill = 300 },
    { cost = 240, fullName = "Formula: Enchant Gloves - Holy Power", itemID = 249536, name = "Enchant Gloves - Holy Power", skill = 300 },
    { cost = 240, fullName = "Formula: Enchant Gloves - Arcane Power", itemID = 249534, name = "Enchant Gloves - Arcane Power", skill = 300 },
    { cost = 240, fullName = "Formula: Enchant Bracer - Superior Intellect", itemID = 249538, name = "Enchant Bracer - Superior Intellect", skill = 300 },
    { cost = 240, fullName = "Formula: Enchant Bracer - Superior Deflection", itemID = 249539, name = "Enchant Bracer - Superior Deflection", skill = 300 },
    { cost = 1000, fullName = "Enchanting Certification", itemID = 271624, name = "Enchanting Certification", skill = 300 },
  } },
  ["Engineering"] = { t = 1795799879, npc = "Fritz Fizzle", side = "Alliance", items = {
    { cost = 45, fullName = "Schematic: SAF-T Tabs", itemID = 264201, name = "SAF-T Tabs", skill = 25 },
    { cost = 45, fullName = "Schematic: SAF-T Dynamite", itemID = 264202, name = "SAF-T Dynamite", skill = 25 },
    { cost = 45, fullName = "Schematic: SAF-T Copper Bomb", itemID = 264203, name = "SAF-T Copper Bomb", skill = 55 },
    { cost = 45, fullName = "Schematic: EZ-Thro Wrap", itemID = 264204, name = "EZ-Thro Wrap", skill = 100 },
    { cost = 45, fullName = "Schematic: No Slip SAF-T Padding", itemID = 264206, name = "No Slip SAF-T Padding", skill = 145 },
    { cost = 45, fullName = "Schematic: EZ-Thro Copper Bomb XL", itemID = 264205, name = "EZ-Thro Copper Bomb XL", skill = 130 },
    { cost = 45, fullName = "Schematic: Satchel of Copper Bombs", itemID = 285285, name = "Satchel of Copper Bombs", skill = 85 },
    { cost = 180, fullName = "Schematic: Whimsical Waistwrap", itemID = 280321, name = "Whimsical Waistwrap", skill = 175 },
    { cost = 180, fullName = "Schematic: Gizmo Girdle", itemID = 280322, name = "Gizmo Girdle", skill = 175 },
    { cost = 180, fullName = "Schematic: Clanking Cord", itemID = 280323, name = "Clanking Cord", skill = 175 },
    { cost = 180, fullName = "Schematic: Floppy Goggles", itemID = 280325, name = "Floppy Goggles", skill = 200 },
    { cost = 180, fullName = "Schematic: EZ-Thro Fireproof Fuse", itemID = 264211, name = "EZ-Thro Fireproof Fuse", skill = 190 },
    { cost = 180, fullName = "Schematic: Stuckbutton Goggles", itemID = 280327, name = "Stuckbutton Goggles", skill = 200 },
    { cost = 180, fullName = "Schematic: Dented Goggles", itemID = 280328, name = "Dented Goggles", skill = 200 },
    { cost = 180, fullName = "Schematic: SAF-T Bell", itemID = 264209, name = "SAF-T Bell", skill = 175 },
    { cost = 180, fullName = "Schematic: Bent Goggles", itemID = 280326, name = "Bent Goggles", skill = 200 },
    { cost = 180, fullName = "Schematic: Satchel of Bronze Bombs", itemID = 285286, name = "Satchel of Bronze Bombs", skill = 165 },
    { cost = 270, fullName = "Schematic: Emergency Field Cloak", itemID = 264216, name = "Emergency Field Cloak", skill = 225 },
    { cost = 270, fullName = "Schematic: Compact Critter Carrier", itemID = 264217, name = "Compact Critter Carrier", skill = 225 },
    { cost = 270, fullName = "Schematic: SAF-T Disposable Parachute", itemID = 264220, name = "SAF-T Disposable Parachute", skill = 250 },
    { cost = 270, fullName = "Schematic: Satchel of Iron Bombs", itemID = 285287, name = "Satchel of Iron Bombs", skill = 230 },
    { cost = 270, fullName = "Schematic: Satchel of Dark Iron Bombs", itemID = 285288, name = "Satchel of Dark Iron Bombs", skill = 285 },
    { cost = 360, fullName = "Schematic: Gnomish Poultryizer", itemID = 264234, name = "Gnomish Poultryizer", skill = 300 },
    { cost = 360, fullName = "Schematic: Ultrasafe Rechargeable Battery", itemID = 264232, name = "Ultrasafe Rechargeable Battery", skill = 300 },
    { cost = 360, fullName = "Schematic: Ultralight Goblin Glider", itemID = 264235, name = "Ultralight Goblin Glider", skill = 300 },
    { cost = 360, fullName = "Schematic: Stealthman 52", itemID = 264237, name = "Stealthman 52", skill = 300 },
    { cost = 1000, fullName = "Engineering Certification", itemID = 271625, name = "Engineering Certification", skill = 300 },
  } },
  ["Leatherworking"] = { t = 1795802932, npc = "Daniel Stitchsong", side = "Alliance", items = {
    { cost = 30, fullName = "Pattern: Wisdom's Leather Belt", itemID = 252770, name = "Wisdom's Leather Belt" },
    { cost = 30, fullName = "Pattern: Defender's Leather Belt", itemID = 252767, name = "Defender's Leather Belt" },
    { cost = 30, fullName = "Pattern: Brawler's Leather Belt", itemID = 252765, name = "Brawler's Leather Belt" },
    { cost = 30, fullName = "Pattern: Totemic Leather Belt", itemID = 252768, name = "Totemic Leather Belt" },
    { cost = 30, fullName = "Pattern: Trapper's Leather Belt", itemID = 252766, name = "Trapper's Leather Belt" },
    { cost = 30, fullName = "Pattern: Stormrider's Leather Belt", itemID = 252769, name = "Stormrider's Leather Belt" },
    { cost = 30, fullName = "Pattern: Brawler's Leather Gloves", itemID = 252777, name = "Brawler's Leather Gloves" },
    { cost = 30, fullName = "Pattern: Stormrider's Leather Kilt", itemID = 252824, name = "Stormrider's Leather Kilt" },
    { cost = 30, fullName = "Pattern: Defender's Leather Kilt", itemID = 252822, name = "Defender's Leather Kilt" },
    { cost = 30, fullName = "Pattern: Totemic Leather Leggings", itemID = 252823, name = "Totemic Leather Leggings" },
    { cost = 30, fullName = "Pattern: Brawler's Leather Legguards", itemID = 252820, name = "Brawler's Leather Legguards" },
    { cost = 30, fullName = "Pattern: Trapper's Leather Legguards", itemID = 252821, name = "Trapper's Leather Legguards" },
    { cost = 30, fullName = "Pattern: Wisdom's Leather Leggings", itemID = 252825, name = "Wisdom's Leather Leggings" },
    { cost = 30, fullName = "Pattern: Wisdom's Leather Tunic", itemID = 252810, name = "Wisdom's Leather Tunic" },
    { cost = 30, fullName = "Pattern: Totemic Leather Tunic", itemID = 252808, name = "Totemic Leather Tunic" },
    { cost = 30, fullName = "Pattern: Brawler's Leather Tunic", itemID = 252805, name = "Brawler's Leather Tunic" },
    { cost = 30, fullName = "Pattern: Defender's Leather Tunic", itemID = 252807, name = "Defender's Leather Tunic" },
    { cost = 30, fullName = "Pattern: Trapper's Leather Tunic", itemID = 252806, name = "Trapper's Leather Tunic" },
    { cost = 30, fullName = "Pattern: Stormrider's Leather Tunic", itemID = 252809, name = "Stormrider's Leather Tunic" },
    { cost = 30, fullName = "Pattern: Defender's Leather Hood", itemID = 252800, name = "Defender's Leather Hood" },
    { cost = 30, fullName = "Pattern: Wisdom's Leather Hood", itemID = 252803, name = "Wisdom's Leather Hood" },
    { cost = 30, fullName = "Pattern: Stormrider's Leather Hood", itemID = 252802, name = "Stormrider's Leather Hood" },
    { cost = 30, fullName = "Pattern: Totemic Leather Hood", itemID = 252801, name = "Totemic Leather Hood" },
    { cost = 30, fullName = "Pattern: Trapper's Leather Hood", itemID = 252799, name = "Trapper's Leather Hood" },
    { cost = 30, fullName = "Pattern: Brawler's Leather Hood", itemID = 252798, name = "Brawler's Leather Hood" },
    { cost = 30, fullName = "Pattern: Trapper's Leather Boots", itemID = 252787, name = "Trapper's Leather Boots" },
    { cost = 30, fullName = "Pattern: Brawler's Leather Boots", itemID = 252786, name = "Brawler's Leather Boots" },
    { cost = 30, fullName = "Pattern: Stormrider's Leather Boots", itemID = 252790, name = "Stormrider's Leather Boots" },
    { cost = 30, fullName = "Pattern: Totemic Leather Boots", itemID = 252789, name = "Totemic Leather Boots" },
    { cost = 30, fullName = "Pattern: Wisdom's Leather Boots", itemID = 252791, name = "Wisdom's Leather Boots" },
    { cost = 30, fullName = "Pattern: Defender's Leather Boots", itemID = 252788, name = "Defender's Leather Boots" },
    { cost = 30, fullName = "Pattern: Stormrider's Leather Gloves", itemID = 252781, name = "Stormrider's Leather Gloves" },
    { cost = 30, fullName = "Pattern: Totemic Leather Gloves", itemID = 252780, name = "Totemic Leather Gloves" },
    { cost = 30, fullName = "Pattern: Defender's Leather Gloves", itemID = 252779, name = "Defender's Leather Gloves" },
    { cost = 30, fullName = "Pattern: Wisdom's Leather Gloves", itemID = 252782, name = "Wisdom's Leather Gloves" },
    { cost = 30, fullName = "Pattern: Trapper's Leather Gloves", itemID = 252778, name = "Trapper's Leather Gloves" },
    { cost = 60, fullName = "Pattern: Stalker's Mail Shoulders", itemID = 252900, name = "Stalker's Mail Shoulders" },
    { cost = 60, fullName = "Pattern: Skulker's Leather Shoulder", itemID = 252849, name = "Skulker's Leather Shoulder" },
    { cost = 60, fullName = "Pattern: Mender's Leather Gloves", itemID = 252842, name = "Mender's Leather Gloves" },
    { cost = 60, fullName = "Pattern: Forceful Thick Armor Kit", itemID = 252834, name = "Forceful Thick Armor Kit" },
    { cost = 60, fullName = "Pattern: Warden's Leather Shoulders", itemID = 252850, name = "Warden's Leather Shoulders" },
    { cost = 60, fullName = "Pattern: Skycaller's Mail Shoulders", itemID = 252901, name = "Skycaller's Mail Shoulders" },
    { cost = 60, fullName = "Pattern: Mender's Mail Shoulders", itemID = 252903, name = "Mender's Mail Shoulders" },
    { cost = 60, fullName = "Pattern: Prowler's Leather Shoulders", itemID = 252848, name = "Prowler's Leather Shoulders" },
    { cost = 60, fullName = "Pattern: Skycaller's Leather Shoulders", itemID = 252851, name = "Skycaller's Leather Shoulders" },
    { cost = 60, fullName = "Pattern: Mender's Leather Shoulders", itemID = 252852, name = "Mender's Leather Shoulders" },
    { cost = 60, fullName = "Pattern: Warden's Leather Gloves", itemID = 252839, name = "Warden's Leather Gloves" },
    { cost = 60, fullName = "Pattern: Skirmisher's Leather Gloves", itemID = 252840, name = "Skirmisher's Leather Gloves" },
    { cost = 60, fullName = "Pattern: Skulker's Leather Gloves", itemID = 252837, name = "Skulker's Leather Gloves" },
    { cost = 60, fullName = "Pattern: Prowler's Leather Gloves", itemID = 252836, name = "Prowler's Leather Gloves" },
    { cost = 60, fullName = "Pattern: Skycaller's Leather Gloves", itemID = 252841, name = "Skycaller's Leather Gloves" },
    { cost = 60, fullName = "Pattern: Stalker's Leather Gloves", itemID = 252838, name = "Stalker's Leather Gloves" },
    { cost = 60, fullName = "Pattern: Skirmisher's Mail Shoulders", itemID = 252902, name = "Skirmisher's Mail Shoulders" },
    { cost = 90, fullName = "Pattern: Skycaller's Mail Bracers", itemID = 252905, name = "Skycaller's Mail Bracers" },
    { cost = 90, fullName = "Pattern: Skulker's Leather Waistguard", itemID = 252873, name = "Skulker's Leather Waistguard" },
    { cost = 90, fullName = "Pattern: Mender's Leather Bracers", itemID = 252857, name = "Mender's Leather Bracers" },
    { cost = 90, fullName = "Pattern: Stalker's Mail Bracers", itemID = 252904, name = "Stalker's Mail Bracers" },
    { cost = 90, fullName = "Pattern: Skulker's Leather Bracers", itemID = 252854, name = "Skulker's Leather Bracers" },
    { cost = 90, fullName = "Pattern: Skirmisher's Mail Bracers", itemID = 252906, name = "Skirmisher's Mail Bracers" },
    { cost = 90, fullName = "Pattern: Skycaller's Leather Bracers", itemID = 252856, name = "Skycaller's Leather Bracers" },
    { cost = 90, fullName = "Pattern: Warden's Leather Bracers", itemID = 252855, name = "Warden's Leather Bracers" },
    { cost = 90, fullName = "Pattern: Mender's Mail Bracers", itemID = 252907, name = "Mender's Mail Bracers" },
    { cost = 90, fullName = "Pattern: Skycaller's Leather Boots", itemID = 252863, name = "Skycaller's Leather Boots" },
    { cost = 90, fullName = "Pattern: Mender's Leather Boots", itemID = 252864, name = "Mender's Leather Boots" },
    { cost = 90, fullName = "Pattern: Skirmisher's Mail Sabatons", itemID = 252912, name = "Skirmisher's Mail Sabatons" },
    { cost = 90, fullName = "Pattern: Mender's Mail Sabatons", itemID = 252913, name = "Mender's Mail Sabatons" },
    { cost = 90, fullName = "Pattern: Skycaller's Mail Sabatons", itemID = 252911, name = "Skycaller's Mail Sabatons" },
    { cost = 90, fullName = "Pattern: Prowler's Leather Boots", itemID = 252860, name = "Prowler's Leather Boots" },
    { cost = 90, fullName = "Pattern: Warden's Leather Boots", itemID = 252862, name = "Warden's Leather Boots" },
    { cost = 90, fullName = "Pattern: Skulker's Leather Boots", itemID = 252861, name = "Skulker's Leather Boots" },
    { cost = 90, fullName = "Pattern: Stalker's Mail Sabatons", itemID = 252910, name = "Stalker's Mail Sabatons" },
    { cost = 90, fullName = "Pattern: Mystic Rugged Armor Kit", itemID = 252941, name = "Mystic Rugged Armor Kit" },
    { cost = 90, fullName = "Pattern: Prowler's Leather Waistguard", itemID = 252872, name = "Prowler's Leather Waistguard" },
    { cost = 90, fullName = "Pattern: Skycaller's Leather Waistguard", itemID = 252875, name = "Skycaller's Leather Waistguard" },
    { cost = 90, fullName = "Pattern: Stalker's Mail Belt", itemID = 252922, name = "Stalker's Mail Belt" },
    { cost = 90, fullName = "Pattern: Skycaller's Mail Belt", itemID = 252923, name = "Skycaller's Mail Belt" },
    { cost = 90, fullName = "Pattern: Mender's Mail Belt", itemID = 252925, name = "Mender's Mail Belt" },
    { cost = 90, fullName = "Pattern: Warden's Leather Waistguard", itemID = 252874, name = "Warden's Leather Waistguard" },
    { cost = 90, fullName = "Pattern: Mender's Leather Waistguard", itemID = 252876, name = "Mender's Leather Waistguard" },
    { cost = 90, fullName = "Pattern: Skirmisher's Mail Belt", itemID = 252924, name = "Skirmisher's Mail Belt" },
    { cost = 90, fullName = "Pattern: Prowler's Leather Bracers", itemID = 252853, name = "Prowler's Leather Bracers" },
    { cost = 1000, fullName = "Leatherworking Certification", itemID = 271626, name = "Leatherworking Certification" },
  } },
  ["Tailoring"] = { t = 1795799872, npc = "Mivin Shadowweave", side = "Alliance", items = {
    { cost = 30, fullName = "Pattern: Silky Boots", itemID = 253892, name = "Silky Boots", skill = 60 },
    { cost = 30, fullName = "Pattern: Pearly Boots", itemID = 253898, name = "Pearly Boots", skill = 60 },
    { cost = 30, fullName = "Pattern: Pristine Boots", itemID = 253890, name = "Pristine Boots", skill = 60 },
    { cost = 30, fullName = "Pattern: Flame Boots", itemID = 253894, name = "Flame Boots", skill = 60 },
    { cost = 30, fullName = "Pattern: Shadow Boots", itemID = 253896, name = "Shadow Boots", skill = 60 },
    { cost = 30, fullName = "Pattern: Shining Boots", itemID = 253900, name = "Shining Boots", skill = 60 },
    { cost = 30, fullName = "Pattern: Shining Gown", itemID = 253972, name = "Shining Gown", skill = 110 },
    { cost = 30, fullName = "Pattern: Shadow Gown", itemID = 253968, name = "Shadow Gown", skill = 110 },
    { cost = 30, fullName = "Pattern: Pristine Gown", itemID = 253962, name = "Pristine Gown", skill = 110 },
    { cost = 30, fullName = "Pattern: Pearly Gown", itemID = 253970, name = "Pearly Gown", skill = 110 },
    { cost = 30, fullName = "Pattern: Flame Gown", itemID = 253966, name = "Flame Gown", skill = 110 },
    { cost = 30, fullName = "Pattern: Silky Circlet", itemID = 253952, name = "Silky Circlet", skill = 100 },
    { cost = 30, fullName = "Pattern: Shining Circlet", itemID = 253960, name = "Shining Circlet", skill = 100 },
    { cost = 30, fullName = "Pattern: Shadow Circlet", itemID = 253956, name = "Shadow Circlet", skill = 100 },
    { cost = 30, fullName = "Pattern: Pristine Circlet", itemID = 253950, name = "Pristine Circlet", skill = 100 },
    { cost = 30, fullName = "Pattern: Pearly Circlet", itemID = 253958, name = "Pearly Circlet", skill = 100 },
    { cost = 30, fullName = "Pattern: Flame Circlet", itemID = 253954, name = "Flame Circlet", skill = 100 },
    { cost = 30, fullName = "Pattern: Silky Sash", itemID = 253928, name = "Silky Sash", skill = 85 },
    { cost = 30, fullName = "Pattern: Shining Sash", itemID = 253936, name = "Shining Sash", skill = 85 },
    { cost = 30, fullName = "Pattern: Shadow Sash", itemID = 253932, name = "Shadow Sash", skill = 85 },
    { cost = 30, fullName = "Pattern: Pearly Sash", itemID = 253934, name = "Pearly Sash", skill = 85 },
    { cost = 30, fullName = "Pattern: Flame Sash", itemID = 253930, name = "Flame Sash", skill = 85 },
    { cost = 30, fullName = "Pattern: Silky Gloves", itemID = 253916, name = "Silky Gloves", skill = 75 },
    { cost = 30, fullName = "Pattern: Shining Gloves", itemID = 253924, name = "Shining Gloves", skill = 75 },
    { cost = 30, fullName = "Pattern: Shadow Gloves", itemID = 253920, name = "Shadow Gloves", skill = 75 },
    { cost = 30, fullName = "Pattern: Pristine Gloves", itemID = 253914, name = "Pristine Gloves", skill = 75 },
    { cost = 30, fullName = "Pattern: Pearly Gloves", itemID = 253922, name = "Pearly Gloves", skill = 75 },
    { cost = 30, fullName = "Pattern: Flame Gloves", itemID = 253918, name = "Flame Gloves", skill = 75 },
    { cost = 30, fullName = "Pattern: Pristine Sash", itemID = 253926, name = "Pristine Sash", skill = 85 },
    { cost = 30, fullName = "Pattern: Silky Gown", itemID = 253964, name = "Silky Gown", skill = 110 },
    { cost = 30, fullName = "Pattern: Flame Leggings", itemID = 253992, name = "Flame Leggings", skill = 125 },
    { cost = 30, fullName = "Pattern: Pearly Leggings", itemID = 253996, name = "Pearly Leggings", skill = 125 },
    { cost = 30, fullName = "Pattern: Pristine Leggings", itemID = 253988, name = "Pristine Leggings", skill = 125 },
    { cost = 30, fullName = "Pattern: Shadow Leggings", itemID = 253994, name = "Shadow Leggings", skill = 125 },
    { cost = 30, fullName = "Pattern: Shining Leggings", itemID = 253998, name = "Shining Leggings", skill = 125 },
    { cost = 30, fullName = "Pattern: Silky Leggings", itemID = 253990, name = "Silky Leggings", skill = 125 },
    { cost = 60, fullName = "Pattern: Black Handwraps", itemID = 254028, name = "Black Handwraps", skill = 165 },
    { cost = 60, fullName = "Pattern: Fiery Handwraps", itemID = 254026, name = "Fiery Handwraps", skill = 165 },
    { cost = 60, fullName = "Pattern: Frothing Handwraps", itemID = 254024, name = "Frothing Handwraps", skill = 165 },
    { cost = 60, fullName = "Pattern: Runecloth Reagent Bag", itemID = 254080, name = "Runecloth Reagent Bag", skill = 215 },
    { cost = 60, fullName = "Pattern: Radiant Waistcord", itemID = 254092, name = "Radiant Waistcord", skill = 215 },
    { cost = 60, fullName = "Pattern: Golden Waistcord", itemID = 254090, name = "Golden Waistcord", skill = 215 },
    { cost = 60, fullName = "Pattern: Gilded Waistcord", itemID = 254082, name = "Gilded Waistcord", skill = 215 },
    { cost = 60, fullName = "Pattern: Frothing Waistcord", itemID = 254084, name = "Frothing Waistcord", skill = 215 },
    { cost = 60, fullName = "Pattern: Fiery Waistcord", itemID = 254086, name = "Fiery Waistcord", skill = 215 },
    { cost = 60, fullName = "Pattern: Black Waistcord", itemID = 254088, name = "Black Waistcord", skill = 215 },
    { cost = 60, fullName = "Pattern: Nethershine Cuffs", itemID = 254070, name = "Nethershine Cuffs", skill = 205 },
    { cost = 60, fullName = "Pattern: Netherpearl Cuffs", itemID = 254068, name = "Netherpearl Cuffs", skill = 205 },
    { cost = 60, fullName = "Pattern: Netherlight Cuffs", itemID = 254072, name = "Netherlight Cuffs", skill = 205 },
    { cost = 60, fullName = "Pattern: Nethergeld Cuffs", itemID = 254062, name = "Nethergeld Cuffs", skill = 205 },
    { cost = 60, fullName = "Pattern: Netherfroth Cuffs", itemID = 254064, name = "Netherfroth Cuffs", skill = 205 },
    { cost = 60, fullName = "Pattern: Netherflame Cuffs", itemID = 254066, name = "Netherflame Cuffs", skill = 205 },
    { cost = 60, fullName = "Pattern: Nethershine Shoulders", itemID = 254058, name = "Nethershine Shoulders", skill = 195 },
    { cost = 60, fullName = "Pattern: Netherpearl Shoulders", itemID = 254056, name = "Netherpearl Shoulders", skill = 195 },
    { cost = 60, fullName = "Pattern: Netherlight Shoulders", itemID = 254060, name = "Netherlight Shoulders", skill = 195 },
    { cost = 60, fullName = "Pattern: Nethergeld Shoulders", itemID = 254050, name = "Nethergeld Shoulders", skill = 195 },
    { cost = 60, fullName = "Pattern: Netherfroth Shoulders", itemID = 254052, name = "Netherfroth Shoulders", skill = 195 },
    { cost = 60, fullName = "Pattern: Netherflame Shoulders", itemID = 254054, name = "Netherflame Shoulders", skill = 195 },
    { cost = 60, fullName = "Pattern: Mageweave Reagent Bag", itemID = 254036, name = "Mageweave Reagent Bag", skill = 190 },
    { cost = 60, fullName = "Pattern: Radiant Handwraps", itemID = 254032, name = "Radiant Handwraps", skill = 165 },
    { cost = 60, fullName = "Pattern: Golden Handwraps", itemID = 254030, name = "Golden Handwraps", skill = 165 },
    { cost = 90, fullName = "Pattern: Radiant Sandals", itemID = 254118, name = "Radiant Sandals", skill = 235 },
    { cost = 90, fullName = "Pattern: Black Sandals", itemID = 254114, name = "Black Sandals", skill = 235 },
    { cost = 90, fullName = "Pattern: Golden Sandals", itemID = 254116, name = "Golden Sandals", skill = 235 },
    { cost = 90, fullName = "Pattern: Gilded Sandals", itemID = 254108, name = "Gilded Sandals", skill = 235 },
    { cost = 90, fullName = "Pattern: Frothing Sandals", itemID = 254110, name = "Frothing Sandals", skill = 235 },
    { cost = 90, fullName = "Pattern: Fiery Sandals", itemID = 254112, name = "Fiery Sandals", skill = 235 },
    { cost = 1000, fullName = "Tailoring Certification", itemID = 271627, name = "Tailoring Certification", skill = 300 },
  } },
}
ns.Data.RecipeDetails = {
  ["Leatherworking:Forceful Thick Armor Kit"] = { createdName = "Use: Teaches you how to craft Forceful Thick Armor Kit.", reagents = { { n = 1, name = "Friendly with this faction." } }, recipeID = 252834, src = "vendor" },
  ["Leatherworking:Mender's Leather Boots"] = { createdName = "Thick Leather (16), Cured Thick Hide (2), Pristine Hide (8), Heavy Silken Thread (2), Iridescent Pearl (6), Pristine Leather (4)", reagents = { { n = 1, name = "Honored with this faction." } }, recipeID = 252864, src = "vendor" },
  ["Leatherworking:Mender's Leather Bracers"] = { createdName = "Thick Leather (12), Cured Heavy Hide (4), Pristine Hide (6), Heavy Silken Thread (2), Iridescent Pearl (4), Pristine Leather (3)", reagents = { { n = 1, name = "Honored with this faction." } }, recipeID = 252857, src = "vendor" },
  ["Leatherworking:Mender's Leather Gloves"] = { createdName = "Heavy Leather (16), Cured Heavy Hide (2), Pristine Hide (2), Silken Thread (2), Iridescent Pearl (2), Pristine Leather", reagents = { { n = 1, name = "Friendly with this faction." } }, recipeID = 252842, src = "vendor" },
  ["Leatherworking:Mender's Leather Shoulders"] = { createdName = "Thick Leather (10), Cured Heavy Hide (3), Pristine Hide (4), Silken Thread (2), Iridescent Pearl (3), Pristine Leather (2)", reagents = { { n = 1, name = "Friendly with this faction." } }, recipeID = 252852, src = "vendor" },
  ["Leatherworking:Mender's Leather Waistguard"] = { createdName = "Rugged Leather (12), Cured Thick Hide (4), Pristine Hide (10), Heavy Silken Thread (2), Iridescent Pearl (8), Pristine Leather (5)", reagents = { { n = 1, name = "Honored with this faction." } }, recipeID = 252876, src = "vendor" },
  ["Leatherworking:Mender's Mail Belt"] = { createdName = "Rugged Leather (12), Cured Thick Hide (4), Pristine Hide (10), Heavy Silken Thread (2), Iridescent Pearl (8), Pristine Leather (5)", reagents = { { n = 1, name = "Honored with this faction." } }, recipeID = 252925, src = "vendor" },
  ["Leatherworking:Mender's Mail Bracers"] = { createdName = "Thick Leather (12), Cured Heavy Hide (4), Pristine Hide (6), Heavy Silken Thread (2), Iridescent Pearl (4), Pristine Leather (3)", reagents = { { n = 1, name = "Honored with this faction." } }, recipeID = 252907, src = "vendor" },
  ["Leatherworking:Mender's Mail Sabatons"] = { createdName = "Thick Leather (16), Cured Thick Hide (2), Pristine Hide (8), Heavy Silken Thread (2), Iridescent Pearl (6), Pristine Leather (4)", reagents = { { n = 1, name = "Honored with this faction." } }, recipeID = 252913, src = "vendor" },
  ["Leatherworking:Mender's Mail Shoulders"] = { createdName = "Thick Leather (10), Cured Heavy Hide (3), Pristine Hide (4), Silken Thread (2), Iridescent Pearl (3), Pristine Leather (2)", reagents = { { n = 1, name = "Friendly with this faction." } }, recipeID = 252903, src = "vendor" },
  ["Leatherworking:Mystic Rugged Armor Kit"] = { createdName = "Use: Teaches you how to craft Mystic Rugged Armor Kit.", reagents = { { n = 1, name = "Honored with this faction." } }, recipeID = 252941, src = "vendor" },
  ["Leatherworking:Prowler's Leather Boots"] = { createdName = "Thick Leather (16), Cured Thick Hide (2), Pristine Hide (8), Heavy Silken Thread (2), Jade (6), Pristine Leather (4)", reagents = { { n = 1, name = "Honored with this faction." } }, recipeID = 252860, src = "vendor" },
  ["Leatherworking:Prowler's Leather Bracers"] = { createdName = "Thick Leather (12), Cured Heavy Hide (4), Pristine Hide (6), Heavy Silken Thread (2), Jade (4), Pristine Leather (3)", reagents = { { n = 1, name = "Honored with this faction." } }, recipeID = 252853, src = "vendor" },
  ["Leatherworking:Prowler's Leather Gloves"] = { createdName = "Heavy Leather (16), Cured Heavy Hide (2), Pristine Hide (2), Silken Thread (2), Jade (2), Pristine Leather", reagents = { { n = 1, name = "Friendly with this faction." } }, recipeID = 252836, src = "vendor" },
  ["Leatherworking:Prowler's Leather Shoulders"] = { createdName = "Thick Leather (10), Cured Heavy Hide (3), Pristine Hide (4), Silken Thread (2), Jade (3), Pristine Leather (2)", reagents = { { n = 1, name = "Friendly with this faction." } }, recipeID = 252848, src = "vendor" },
  ["Leatherworking:Prowler's Leather Waistguard"] = { createdName = "Rugged Leather (12), Cured Thick Hide (4), Pristine Hide (10), Heavy Silken Thread (2), Jade (8), Pristine Leather (5)", reagents = { { n = 1, name = "Honored with this faction." } }, recipeID = 252872, src = "vendor" },
  ["Leatherworking:Skirmisher's Leather Gloves"] = { createdName = "Heavy Leather (16), Cured Heavy Hide (2), Pristine Hide (2), Silken Thread (2), Citrine (2), Pristine Leather", reagents = { { n = 1, name = "Friendly with this faction." } }, recipeID = 252840, src = "vendor" },
  ["Leatherworking:Skirmisher's Mail Belt"] = { createdName = "Rugged Leather (12), Cured Thick Hide (4), Pristine Hide (10), Heavy Silken Thread (2), Citrine (8), Pristine Leather (5)", reagents = { { n = 1, name = "Honored with this faction." } }, recipeID = 252924, src = "vendor" },
  ["Leatherworking:Skirmisher's Mail Bracers"] = { createdName = "Thick Leather (12), Cured Heavy Hide (4), Pristine Hide (6), Heavy Silken Thread (2), Citrine (4), Pristine Leather (3)", reagents = { { n = 1, name = "Honored with this faction." } }, recipeID = 252906, src = "vendor" },
  ["Leatherworking:Skirmisher's Mail Sabatons"] = { createdName = "Thick Leather (16), Cured Thick Hide (2), Pristine Hide (8), Heavy Silken Thread (2), Citrine (6), Pristine Leather (4)", reagents = { { n = 1, name = "Honored with this faction." } }, recipeID = 252912, src = "vendor" },
  ["Leatherworking:Skirmisher's Mail Shoulders"] = { createdName = "Thick Leather (10), Cured Heavy Hide (3), Pristine Hide (4), Silken Thread (2), Citrine (3), Pristine Leather (2)", reagents = { { n = 1, name = "Friendly with this faction." } }, recipeID = 252902, src = "vendor" },
  ["Leatherworking:Skulker's Leather Boots"] = { createdName = "Thick Leather (16), Cured Thick Hide (2), Pristine Hide (8), Heavy Silken Thread (2), Spider's Silk (6), Pristine Leather (4)", reagents = { { n = 1, name = "Honored with this faction." } }, recipeID = 252861, src = "vendor" },
  ["Leatherworking:Skulker's Leather Bracers"] = { createdName = "Thick Leather (12), Cured Heavy Hide (4), Pristine Hide (6), Heavy Silken Thread (2), Spider's Silk (4), Pristine Leather (3)", reagents = { { n = 1, name = "Honored with this faction." } }, recipeID = 252854, src = "vendor" },
  ["Leatherworking:Skulker's Leather Gloves"] = { createdName = "Heavy Leather (16), Cured Heavy Hide (2), Pristine Hide (2), Silken Thread (2), Spider's Silk (2), Pristine Leather", reagents = { { n = 1, name = "Friendly with this faction." } }, recipeID = 252837, src = "vendor" },
  ["Leatherworking:Skulker's Leather Shoulder"] = { createdName = "Thick Leather (10), Cured Heavy Hide (3), Pristine Hide (4), Silken Thread (2), Spider's Silk (3), Pristine Leather (2)", reagents = { { n = 1, name = "Friendly with this faction." } }, recipeID = 252849, src = "vendor" },
  ["Leatherworking:Skulker's Leather Waistguard"] = { createdName = "Rugged Leather (12), Cured Thick Hide (4), Pristine Hide (10), Heavy Silken Thread (2), Spider's Silk (8), Pristine Leather (5)", reagents = { { n = 1, name = "Honored with this faction." } }, recipeID = 252873, src = "vendor" },
  ["Leatherworking:Skycaller's Leather Boots"] = { createdName = "Thick Leather (16), Cured Thick Hide (2), Pristine Hide (8), Heavy Silken Thread (2), Elemental Water (6), Pristine Leather (4)", reagents = { { n = 1, name = "Honored with this faction." } }, recipeID = 252863, src = "vendor" },
  ["Leatherworking:Skycaller's Leather Bracers"] = { createdName = "Thick Leather (12), Cured Heavy Hide (4), Pristine Hide (6), Heavy Silken Thread (2), Elemental Water (4), Pristine Leather (3)", reagents = { { n = 1, name = "Honored with this faction." } }, recipeID = 252856, src = "vendor" },
  ["Leatherworking:Skycaller's Leather Gloves"] = { createdName = "Heavy Leather (16), Cured Heavy Hide (2), Pristine Hide (2), Silken Thread (2), Elemental Water (2), Pristine Leather", reagents = { { n = 1, name = "Friendly with this faction." } }, recipeID = 252841, src = "vendor" },
  ["Leatherworking:Skycaller's Leather Shoulders"] = { createdName = "Thick Leather (10), Cured Heavy Hide (3), Pristine Hide (4), Silken Thread (2), Elemental Water (3), Pristine Leather (2)", reagents = { { n = 1, name = "Friendly with this faction." } }, recipeID = 252851, src = "vendor" },
  ["Leatherworking:Skycaller's Leather Waistguard"] = { createdName = "Rugged Leather (12), Cured Thick Hide (4), Pristine Hide (10), Heavy Silken Thread (2), Elemental Water (8), Pristine Leather (5)", reagents = { { n = 1, name = "Honored with this faction." } }, recipeID = 252875, src = "vendor" },
  ["Leatherworking:Skycaller's Mail Belt"] = { createdName = "Rugged Leather (12), Cured Thick Hide (4), Pristine Hide (10), Heavy Silken Thread (2), Elemental Water (8), Pristine Leather (5)", reagents = { { n = 1, name = "Honored with this faction." } }, recipeID = 252923, src = "vendor" },
  ["Leatherworking:Skycaller's Mail Bracers"] = { createdName = "Thick Leather (12), Cured Heavy Hide (4), Pristine Hide (6), Heavy Silken Thread (2), Elemental Water (4), Pristine Leather (3)", reagents = { { n = 1, name = "Honored with this faction." } }, recipeID = 252905, src = "vendor" },
  ["Leatherworking:Skycaller's Mail Sabatons"] = { createdName = "Thick Leather (16), Cured Thick Hide (2), Pristine Hide (8), Heavy Silken Thread (2), Elemental Water (6), Pristine Leather (4)", reagents = { { n = 1, name = "Honored with this faction." } }, recipeID = 252911, src = "vendor" },
  ["Leatherworking:Skycaller's Mail Shoulders"] = { createdName = "Thick Leather (10), Cured Heavy Hide (3), Pristine Hide (4), Silken Thread (2), Elemental Water (3), Pristine Leather (2)", reagents = { { n = 1, name = "Friendly with this faction." } }, recipeID = 252901, src = "vendor" },
  ["Leatherworking:Stalker's Leather Gloves"] = { createdName = "Heavy Leather (16), Cured Heavy Hide (2), Pristine Hide (2), Silken Thread (2), Elemental Air (2), Pristine Leather", reagents = { { n = 1, name = "Friendly with this faction." } }, recipeID = 252838, src = "vendor" },
  ["Leatherworking:Stalker's Mail Belt"] = { createdName = "Rugged Leather (12), Cured Thick Hide (4), Pristine Hide (10), Heavy Silken Thread (2), Elemental Air (8), Pristine Leather (5)", reagents = { { n = 1, name = "Honored with this faction." } }, recipeID = 252922, src = "vendor" },
  ["Leatherworking:Stalker's Mail Bracers"] = { createdName = "Thick Leather (12), Cured Heavy Hide (4), Pristine Hide (6), Heavy Silken Thread (2), Elemental Air (4), Pristine Leather (3)", reagents = { { n = 1, name = "Honored with this faction." } }, recipeID = 252904, src = "vendor" },
  ["Leatherworking:Stalker's Mail Sabatons"] = { createdName = "Thick Leather (16), Cured Thick Hide (2), Pristine Hide (8), Heavy Silken Thread (2), Elemental Air (6), Pristine Leather (4)", reagents = { { n = 1, name = "Honored with this faction." } }, recipeID = 252910, src = "vendor" },
  ["Leatherworking:Stalker's Mail Shoulders"] = { createdName = "Thick Leather (10), Cured Heavy Hide (3), Pristine Hide (4), Silken Thread (2), Elemental Air (3), Pristine Leather (2)", reagents = { { n = 1, name = "Friendly with this faction." } }, recipeID = 252900, src = "vendor" },
  ["Leatherworking:Warden's Leather Boots"] = { createdName = "Thick Leather (16), Cured Thick Hide (2), Pristine Hide (8), Heavy Silken Thread (2), Elemental Earth (6), Pristine Leather (4)", reagents = { { n = 1, name = "Honored with this faction." } }, recipeID = 252862, src = "vendor" },
  ["Leatherworking:Warden's Leather Bracers"] = { createdName = "Thick Leather (12), Cured Heavy Hide (4), Pristine Hide (6), Heavy Silken Thread (2), Elemental Earth (4), Pristine Leather (3)", reagents = { { n = 1, name = "Honored with this faction." } }, recipeID = 252855, src = "vendor" },
  ["Leatherworking:Warden's Leather Gloves"] = { createdName = "Heavy Leather (16), Cured Heavy Hide (2), Pristine Hide (2), Silken Thread (2), Elemental Earth (2), Pristine Leather", reagents = { { n = 1, name = "Friendly with this faction." } }, recipeID = 252839, src = "vendor" },
  ["Leatherworking:Warden's Leather Shoulders"] = { createdName = "Thick Leather (10), Cured Heavy Hide (3), Pristine Hide (4), Silken Thread (2), Elemental Earth (3), Pristine Leather (2)", reagents = { { n = 1, name = "Friendly with this faction." } }, recipeID = 252850, src = "vendor" },
  ["Leatherworking:Warden's Leather Waistguard"] = { createdName = "Rugged Leather (12), Cured Thick Hide (4), Pristine Hide (10), Heavy Silken Thread (2), Elemental Earth (8), Pristine Leather (5)", reagents = { { n = 1, name = "Honored with this faction." } }, recipeID = 252874, src = "vendor" },
}
-- END GENERATED
