-- Craftsman's Writs (named crafting orders). Each order is a daily quest: bring the writ and the
-- crafted item to the customer for supply-faction reputation and a Coin Pouch. Opening a Sealed
-- Journeyman's / Expert's / Artisan's Writ gives a random order of that tier. The crafted item
-- must not be soulbound.
--
-- Seed data: Wowhead "Craftsman's Writs Overview" guide (WoW: Forever) plus the Conquest Capped
-- writ guide for customers Wowhead doesn't list (Nov 2026). Customer, zone, quest ID, reputation
-- and coin are re-learned from your own turn-ins and override this table.
local _, ns = ...

ns.Data.WRIT_REP = { J = 75, E = 125, A = 200 }
-- Coin pouch money per tier from the guides (copper); replaced by your own averages.
ns.Data.WRIT_COIN = {
  J = { min = 2200, max = 4500 },
  E = { min = 5000, max = 9000 },
  A = { min = 7500, max = 15200 },
}
ns.Data.COIN_POUCH_ITEM = 284584
ns.Data.WRIT_PREFIX = "Craftsman's Writ: "

ns.Data.ZONE_CONTINENT = {
  ["Ashenvale"] = "Kalimdor", ["Stonetalon Mountains"] = "Kalimdor", ["Thousand Needles"] = "Kalimdor",
  ["Moonglade"] = "Kalimdor", ["Feralas"] = "Kalimdor", ["Felwood"] = "Kalimdor", ["Desolace"] = "Kalimdor",
  ["Un'Goro Crater"] = "Kalimdor", ["Dustwallow Marsh"] = "Kalimdor", ["Tanaris"] = "Kalimdor",
  ["Azshara"] = "Kalimdor", ["Winterspring"] = "Kalimdor", ["Silithus"] = "Kalimdor",
  ["The Barrens"] = "Kalimdor", ["Darkshore"] = "Kalimdor",
  ["Arathi Highlands"] = "Eastern Kingdoms", ["Duskwood"] = "Eastern Kingdoms",
  ["Alterac Mountains"] = "Eastern Kingdoms", ["Hillsbrad Foothills"] = "Eastern Kingdoms",
  ["Stranglethorn Vale"] = "Eastern Kingdoms", ["Wetlands"] = "Eastern Kingdoms",
  ["The Hinterlands"] = "Eastern Kingdoms", ["Swamp of Sorrows"] = "Eastern Kingdoms",
  ["Searing Gorge"] = "Eastern Kingdoms", ["Badlands"] = "Eastern Kingdoms",
  ["Riverglades"] = "Eastern Kingdoms", ["Deadwind Pass"] = "Eastern Kingdoms",
  ["Blasted Lands"] = "Eastern Kingdoms", ["Eastern Plaguelands"] = "Eastern Kingdoms",
  ["Western Plaguelands"] = "Eastern Kingdoms", ["Burning Steppes"] = "Eastern Kingdoms",
  ["Redridge Mountains"] = "Eastern Kingdoms",
}

local writs = {}
ns.Data.Writs = writs

-- id, tier, profession, skill, required item, customer, zone, quantity
local function W(id, tier, prof, skill, name, npc, zone, qty)
  writs[#writs + 1] = {
    itemID = id, tier = tier, prof = prof, skill = skill,
    name = name, npc = npc, zone = zone, qty = qty or 1,
  }
end

-- Journeyman (75 reputation)
W(264011, "J", "Alchemy", nil, "Elixir of Ogre's Strength", "Sos'mol", "Alterac Mountains")
W(264012, "J", "Alchemy", 120, "Elixir of Wisdom", "Muggol Breezebeard", "Arathi Highlands")
W(264013, "J", "Alchemy", 145, "Lesser Mana Potion", "Ash'alari", "Ashenvale")
W(264014, "J", "Alchemy", 160, "Shadow Protection Potion", "Kzixx", "Duskwood")
W(264015, "J", "Alchemy", 175, "Free Action Potion", "Webbed Mudsnout Gnoll", "Hillsbrad Foothills")
W(264016, "J", "Alchemy", 165, "Elixir of Lesser Agility", "Ziz Fizziks", "Stonetalon Mountains")
W(264017, "J", "Alchemy", 150, "Lesser Troll's Blood Elixir", "Short John Mithril", "Stranglethorn Vale")
W(264018, "J", "Alchemy", 215, "Elixir of Defense", "Rizzle Brassbolts", "Thousand Needles")
W(264019, "J", "Alchemy", 120, "Draught of Water Breathing", "Kixxle", "Wetlands")
W(264020, "J", "Blacksmithing", 115, "Pearl-Handled Dagger", "Alan Sneeks", "Alterac Mountains")
W(264021, "J", "Blacksmithing", 130, "Golden Rod", "Muggol Breezebeard", "Arathi Highlands")
W(264022, "J", "Blacksmithing", 145, "Iridescent Hammer", "Cowardly Peon", "Ashenvale")
W(264023, "J", "Blacksmithing", 75, "Silver Skeleton Key", "Battered Trunk", "Duskwood")
W(264024, "J", "Blacksmithing", 135, "Heavy Bronze Mace", "Gorgrash", "Hillsbrad Foothills")
W(264025, "J", "Blacksmithing", 120, "Rough Bronze Leggings", "Ziz Fizziks", "Stonetalon Mountains")
W(264026, "J", "Blacksmithing", 155, "Green Iron Gauntlets", '"Sea Wolf" MacKinley', "Stranglethorn Vale")
W(264027, "J", "Blacksmithing", 110, "Big Bronze Knife", '"Plucky" Johnson', "Thousand Needles")
W(264028, "J", "Blacksmithing", 150, "Green Iron Boots", "Kixxle", "Wetlands")
W(264029, "J", "Engineering", 160, "Ornate Spyglass", "Alan Sneeks", "Alterac Mountains")
W(264030, "J", "Engineering", 175, "Explosive Sheep", "Alyce", "Arathi Highlands")
W(264031, "J", "Engineering", 170, "Moonsight Rifle", "Grembly", "Ashenvale")
W(264032, "J", "Engineering", 165, "Minor Recombobulator", "Kzixx", "Duskwood")
W(264033, "J", "Engineering", 115, "Practice Lock", "Gorgrash", "Hillsbrad Foothills")
W(264034, "J", "Engineering", 145, "Shadow Goggles", "Ziz Fizziks", "Stonetalon Mountains")
W(264035, "J", "Engineering", 150, "Gnomish Universal Remote", "Scooty", "Stranglethorn Vale")
W(264036, "J", "Engineering", 140, "Big Bronze Bomb", "Razzeric", "Thousand Needles")
W(264037, "J", "Engineering", 125, "Crafted Solid Shot", "Kixxle", "Wetlands", 200)
W(264038, "J", "Leatherworking", 125, "Heavy Leather Ball", "Sos'mol", "Alterac Mountains")
W(264039, "J", "Leatherworking", 105, "Fine Leather Pants", "Alyce", "Arathi Highlands")
W(264040, "J", "Leatherworking", 135, "Herbalist's Gloves", "Murache", "Ashenvale")
W(264041, "J", "Leatherworking", 100, "Dark Leather Tunic", "Kzixx", "Duskwood")
W(264042, "J", "Leatherworking", 140, "Pilferer's Gloves", "Kris Legace", "Hillsbrad Foothills")
W(264043, "J", "Leatherworking", 145, "Heavy Quiver", "Ziz Fizziks", "Stonetalon Mountains")
W(264044, "J", "Leatherworking", 140, "Dark Leather Shoulders", "Narkk", "Stranglethorn Vale")
W(264045, "J", "Leatherworking", 150, "Barbaric Gloves", "Goblin Pit Boss", "Thousand Needles")
W(264046, "J", "Leatherworking", 120, "Red Whelp Gloves", "Kixxle", "Wetlands")
W(264047, "J", "Tailoring", 130, "Lesser Wizard's Robe", "Alan Sneeks", "Alterac Mountains")
W(264048, "J", "Tailoring", 100, "Blue Overalls", "Alyce", "Arathi Highlands")
W(264049, "J", "Tailoring", 130, "Azure Silk Hood", "Cowardly Peon", "Ashenvale")
W(264050, "J", "Tailoring", 145, "Small Silk Pack", "Kzixx", "Duskwood")
W(264051, "J", "Tailoring", 125, "Phoenix Pants", "Bath'rah the Windwatcher", "Alterac Mountains")
W(264052, "J", "Tailoring", 80, "Red Woolen Boots", "Ziz Fizziks", "Stonetalon Mountains")
W(264053, "J", "Tailoring", 95, "Colorful Kilt", "Hekshi", "Stranglethorn Vale")
W(264054, "J", "Tailoring", 115, "Greater Adept's Robe", "Magus Tirth", "Thousand Needles")
W(264055, "J", "Tailoring", 135, "Spider Silk Slippers", "Kixxle", "Wetlands")

-- Expert (125 reputation)
W(264056, "E", "Alchemy", 205, "Frost Protection Potion", "Lotwil Veriatus", "Badlands")
W(264057, "E", "Alchemy", 185, "Lesser Invisibility Potion", "Centaur Pariah", "Desolace")
W(264058, "E", "Alchemy", 230, "Lesser Stoneshield Potion", "Mudcrush Durtfeet", "Dustwallow Marsh")
W(264059, "E", "Alchemy", 210, "Nature Protection Potion", "Greta Mosshoof", "Felwood")
W(264060, "E", "Alchemy", 220, "Catseye Draught", "Scout Raroul", "Feralas")
W(264061, "E", "Alchemy", 195, "Great Rage Potion", "Dendrite Starblaze", "Moonglade")
W(264062, "E", "Alchemy", 180, "Mana Potion", "Spek", "Riverglades")
W(264063, "E", "Alchemy", 210, "Fire Protection Potion", "Durganon", "Searing Gorge")
W(264064, "E", "Alchemy", 190, "Shadow Oil", "Mukomonji", "Swamp of Sorrows")
W(264065, "E", "Alchemy", 225, "Goblin Rocket Fuel", "Alchemist Pestlezugg", "Tanaris") -- Engineering can make it too
W(264066, "E", "Alchemy", 205, "Elixir of Agility", "Juo", "The Hinterlands")
W(264067, "E", "Alchemy", 225, "Wildvine Potion", "Spark Nilminer", "Un'Goro Crater")
W(264068, "E", "Blacksmithing", 210, "Steel Plate Helm", "Furious Shadowforge Digger", "Badlands")
W(264069, "E", "Blacksmithing", 200, "Inlaid Mithril Cylinder", "Bibbly F'utzbuckle", "Desolace")
W(264070, "E", "Blacksmithing", 190, "Steel Weapon Chain", "Ugbert", "Dustwallow Marsh")
W(264071, "E", "Blacksmithing", 220, "Ornate Mithril Shoulders", "Taronn Redfeather", "Felwood")
W(264072, "E", "Blacksmithing", 220, "Blue Glittering Axe", "Scout Raroul", "Feralas")
W(264073, "E", "Blacksmithing", 180, "Moonsteel Broadsword", "Meliri", "Moonglade")
W(264074, "E", "Blacksmithing", 190, "Golden Scale Coif", "Spek", "Riverglades")
W(264075, "E", "Blacksmithing", 175, "Solid Sharpening Stone", "Master Smith Burninate", "Searing Gorge")
W(264076, "E", "Blacksmithing", nil, "Wicked Mithril Blade", nil, "Swamp of Sorrows") -- zone from ForeverCourier's data
W(264077, "E", "Blacksmithing", 180, "Truesilver Rod", "Spigot Operator Luglunket", "Tanaris")
W(264078, "E", "Blacksmithing", nil, "Golden Scale Gauntlets", "Gilveradin Sunchaser", "The Hinterlands")
W(264079, "E", "Blacksmithing", 210, "Heavy Mithril Axe", "Torwa Pathfinder", "Un'Goro Crater")
W(264080, "E", "Engineering", nil, "Mechanical Dragonling", nil, "Badlands")
W(264081, "E", "Engineering", 185, "Advanced Target Dummy", "Bibbly F'utzbuckle", "Desolace")
W(264082, "E", "Engineering", 205, "Craftsman's Monocle", "The Ravenous", "Dustwallow Marsh")
W(264083, "E", "Engineering", 215, "Goblin Land Mine", "Jessir Moonbow", "Felwood")
W(264084, "E", "Engineering", 240, "Catseye Ultra Goggles", "Scout Raroul", "Feralas")
W(264085, "E", "Engineering", 200, "Unstable Trigger", "Narianna", "Moonglade")
W(264086, "E", "Engineering", 185, "Flash Bomb", "Spek", "Riverglades")
W(264087, "E", "Engineering", 225, "Fire Goggles", "Durganon", "Searing Gorge")
W(264088, "E", "Engineering", 215, "Mithril Frag Bomb", "Bullets Bigblast", "Swamp of Sorrows")
W(264089, "E", "Engineering", 175, "Gyromatic Micro-Adjuster", "Jhordy Lapforge", "Tanaris")
W(264090, "E", "Engineering", 200, "Mechanical Repair Kit", "Rhapsody Shindigger", "The Hinterlands")
W(264091, "E", "Engineering", nil, "Dark Iron Bomb", nil, "Un'Goro Crater") -- zone from ForeverCourier's data
W(264092, "E", "Leatherworking", 195, "Comfortable Leather Hat", "Garek", "Badlands")
W(264093, "E", "Leatherworking", 180, "Guardian Cloak", "Azore Aldamort", "Desolace")
W(264094, "E", "Leatherworking", 180, "Dusky Bracers", "The Ravenous", "Dustwallow Marsh")
W(264095, "E", "Leatherworking", 220, "Wild Leather Helmet", "Ivy Leafrunner", "Felwood")
W(264096, "E", "Leatherworking", nil, "Wild Leather Shoulders", "Scout Raroul", "Feralas")
W(264097, "E", "Leatherworking", 220, "Quickdraw Quiver", "Narianna", "Moonglade")
W(264098, "E", "Leatherworking", 195, "Swift Boots", "Spek", "Riverglades")
W(264099, "E", "Leatherworking", 205, "Nightscape Shoulders", "Evonice Sootsmoker", "Searing Gorge")
W(264100, "E", "Leatherworking", 215, "Big Voodoo Mask", "Mukomonji", "Swamp of Sorrows")
W(264101, "E", "Leatherworking", 210, "Big Voodoo Robe", "Yeh'kinya", "Tanaris")
W(264102, "E", "Leatherworking", 205, "Turtle Scale Breastplate", "Juo", "The Hinterlands")
W(264103, "E", "Leatherworking", 220, "Thick Leather Ammo Pouch", "Nergal", "Un'Goro Crater")
W(264104, "E", "Tailoring", 205, "Mageweave Bag", "Rigglefuzz", "Badlands")
W(264105, "E", "Tailoring", 205, "Shadoweave Gloves", "Willow", "Desolace")
W(264106, "E", "Tailoring", 185, "Crimson Silk Robe", "Tabetha", "Dustwallow Marsh")
W(264107, "E", "Tailoring", 195, "Shadoweave Robe", "Eridan Bluewind", "Felwood")
W(264108, "E", "Tailoring", nil, "Enchanted Mageweave Pouch", "Impsy", "Felwood")
W(264109, "E", "Tailoring", 185, "Star Belt", "Mylentha Riverbend", "Moonglade")
W(264110, "E", "Tailoring", 185, "Black Mageweave Vest", "Spek", "Riverglades")
W(264111, "E", "Tailoring", 195, "Red Mageweave Pants", "Lookout Captain Lolo Longstriker", "Searing Gorge")
W(264112, "E", "Tailoring", 190, "Orange Martial Shirt", "Bullets Bigblast", "Swamp of Sorrows")
W(264113, "E", "Tailoring", 185, "White Bandit Mask", "Vizzklick", "Tanaris")
W(264114, "E", "Tailoring", 205, "Cindercloth Robe", "Atal'ai Exile", "The Hinterlands")
W(264115, "E", "Tailoring", 180, "Earthen Silk Belt", "Petra Grossen", "Un'Goro Crater")

-- Artisan (200 reputation)
W(264116, "A", "Alchemy", 265, "Potion of Demonslaying", "Archmage Xylem", "Azshara")
W(264117, "A", "Alchemy", 245, "Dreamless Sleep Potion", "Kum'isha the Collector", "Blasted Lands")
W(264118, "A", "Alchemy", nil, "Greater Fire Protection Potion", nil, "Burning Steppes") -- zone from ForeverCourier's data
W(264119, "A", "Alchemy", 265, "Draught of Detect Demon", "Hastings", "Deadwind Pass")
W(264120, "A", "Alchemy", 255, "Gift of Arthas", "Adon", "Eastern Plaguelands")
W(264121, "A", "Alchemy", nil, "Flask of Chromatic Resistance", nil, nil)
W(264122, "A", "Alchemy", nil, "Limited Invulnerability Potion", nil, "Silithus") -- zone from ForeverCourier's data
W(264123, "A", "Alchemy", nil, "Major Rejuvenation Potion", nil, "Western Plaguelands") -- zone from ForeverCourier's data
W(264124, "A", "Alchemy", nil, "Distilled Firewater", "Bor'dorc", "Winterspring")
W(264125, "A", "Blacksmithing", nil, "Radiant Circlet", nil, "Azshara")
W(264126, "A", "Blacksmithing", 255, "Radiant Belt", "Kum'isha the Collector", "Blasted Lands")
W(264127, "A", "Blacksmithing", nil, "Orcish War Leggings", nil, "Burning Steppes") -- zone from ForeverCourier's data
W(264128, "A", "Blacksmithing", nil, "Mithril Spurs", "Calliard", "Deadwind Pass")
W(264129, "A", "Blacksmithing", nil, "Imperial Plate Chest", nil, nil)
W(264130, "A", "Blacksmithing", nil, "Darkrune Gauntlets", nil, nil)
W(264131, "A", "Blacksmithing", nil, "Huge Thorium Battleaxe", nil, nil)
W(264132, "A", "Blacksmithing", nil, "Arcanite Skeleton Key", nil, nil)
W(264133, "A", "Blacksmithing", nil, "Ebon Shiv", "Xizzer Fizzbolt", "Winterspring")
W(264134, "A", "Engineering", nil, "Masterwork Target Dummy", "Rayan Dawnrisen", "Azshara")
W(264135, "A", "Engineering", nil, "Green Lens", nil, "Blasted Lands") -- zone from ForeverCourier's data
W(264136, "A", "Engineering", nil, "Lifelike Mechanical Toad", nil, nil)
W(264137, "A", "Engineering", nil, "Gnomish Alarm-O-Bot", "Hastings", "Deadwind Pass")
W(264138, "A", "Engineering", nil, "Goblin Jumper Cables XL", nil, nil)
W(264139, "A", "Engineering", nil, "Field Repair Bot 74A", nil, nil)
W(264140, "A", "Engineering", 270, "Truesilver Transformer", "Khur Hornstriker", "Silithus")
W(264141, "A", "Engineering", nil, "Sniper Scope", nil, "Western Plaguelands")
W(264142, "A", "Engineering", nil, "Tranquil Mechanical Yeti", nil, nil)
W(264143, "A", "Leatherworking", nil, "Wicked Leather Pants", nil, nil)
W(264144, "A", "Leatherworking", nil, "Gordok Ogre Suit", nil, nil) -- Tailoring can make it too
W(264145, "A", "Leatherworking", nil, "Volcanic Breastplate", nil, nil)
W(264146, "A", "Leatherworking", 285, "Runic Leather Headband", "Hastings", "Deadwind Pass")
W(264147, "A", "Leatherworking", 260, "Wicked Leather Bracers", "Quartermaster Miranda Breechlock", "Eastern Plaguelands")
W(264148, "A", "Leatherworking", nil, "Chimeric Vest", "Earthcaller Franzahl", "Winterspring")
W(264149, "A", "Leatherworking", nil, "Heavy Scorpid Helm", nil, nil)
W(264150, "A", "Leatherworking", 270, "Runic Leather Bracers", "Fallen Adventurer", "Western Plaguelands")
W(264151, "A", "Leatherworking", nil, "Frostsaber Boots", nil, "Winterspring") -- zone from ForeverCourier's data
W(264152, "A", "Tailoring", nil, "Wizardweave Turban", nil, nil)
W(264153, "A", "Tailoring", 230, "Runecloth Bag", "Kum'isha the Collector", "Blasted Lands")
W(264154, "A", "Tailoring", 250, "Runecloth Boots", "Gorzeeki Wildeyes", "Burning Steppes")
W(264155, "A", "Tailoring", 155, "Tuxedo Jacket", "Hastings", "Deadwind Pass")
W(264156, "A", "Tailoring", nil, "Felcloth Boots", nil, "Eastern Plaguelands")
W(264157, "A", "Tailoring", nil, "Cenarion Herb Bag", nil, nil)
W(264158, "A", "Tailoring", 215, "Shadoweave Mask", "Hermit Ortell", "Silithus")
W(264159, "A", "Tailoring", nil, "Ghostweave Vest", nil, nil)
W(264160, "A", "Tailoring", nil, "Soul Pouch", nil, "Winterspring")

-- Writ quests are numbered like the writ items: quest ID = item ID - 169800. Checked against
-- Wowhead (Herbalist's Gloves 264040 -> 94240, Runic Leather Headband 264146 -> 94346) and in
-- game (Distilled Firewater 264124 -> 94324). Writs.lua still checks each quest title in game.
ns.Data.WRIT_QUEST_OFFSET = 169800
ns.Data.WRIT_ITEM_FIRST, ns.Data.WRIT_ITEM_LAST = 264011, 264160

-- The item each writ asks for, by writ item ID: from the built-in IDs, the classic item
-- database and IDs learned in game, cross-checked against ForeverCourier 1.10.2's writ data
-- (all 150 agree, 2026-11-27). Items.lua registers them by the writ's item name.
ns.Data.WritItemIDs = {
  [264011] = 3391, [264012] = 3383, [264013] = 3385, [264014] = 6048, [264015] = 5634,
  [264016] = 3390, [264017] = 3388, [264018] = 8951, [264019] = 5996, [264020] = 5540,
  [264021] = 11128, [264022] = 5541, [264023] = 15869, [264024] = 3491, [264025] = 2865,
  [264026] = 3485, [264027] = 3848, [264028] = 3484, [264029] = 5507, [264030] = 4384,
  [264031] = 4383, [264032] = 4381, [264033] = 6712, [264034] = 4373, [264035] = 7506,
  [264036] = 4380, [264037] = 8069, [264038] = 18662, [264039] = 5958, [264040] = 7349,
  [264041] = 2317, [264042] = 7358, [264043] = 7371, [264044] = 4252, [264045] = 4254,
  [264046] = 7284, [264047] = 5766, [264048] = 6263, [264049] = 7048, [264050] = 4245,
  [264051] = 4317, [264052] = 4313, [264053] = 10048, [264054] = 6264, [264055] = 4321,
  [264056] = 6050, [264057] = 3823, [264058] = 4623, [264059] = 6052, [264060] = 10592,
  [264061] = 5633, [264062] = 3827, [264063] = 6049, [264064] = 3824, [264065] = 9061,
  [264066] = 8949, [264067] = 9144, [264068] = 7922, [264069] = 9060, [264070] = 6041,
  [264071] = 7928, [264072] = 7942, [264073] = 3853, [264074] = 3837, [264075] = 7964,
  [264076] = 7943, [264077] = 11144, [264078] = 9366, [264079] = 7941, [264080] = 4396,
  [264081] = 4392, [264082] = 4393, [264083] = 4395, [264084] = 10501, [264085] = 10560,
  [264086] = 4852, [264087] = 10500, [264088] = 10514, [264089] = 10498, [264090] = 11590,
  [264091] = 16005, [264092] = 8174, [264093] = 5965, [264094] = 7378, [264095] = 8214,
  [264096] = 8210, [264097] = 8217, [264098] = 7391, [264099] = 8192, [264100] = 8201,
  [264101] = 8200, [264102] = 8189, [264103] = 8218, [264104] = 10050, [264105] = 10023,
  [264106] = 7063, [264107] = 10004, [264108] = 22246, [264109] = 4329, [264110] = 9998,
  [264111] = 10009, [264112] = 10052, [264113] = 10008, [264114] = 10042, [264115] = 7061,
  [264116] = 9224, [264117] = 12190, [264118] = 13457, [264119] = 9233, [264120] = 9088,
  [264121] = 13513, [264122] = 3387, [264123] = 18253, [264124] = 246948, [264125] = 12417,
  [264126] = 12416, [264127] = 7929, [264128] = 7969, [264129] = 12422, [264130] = 20549,
  [264131] = 12775, [264132] = 15872, [264133] = 7947, [264134] = 16023, [264135] = 10504,
  [264136] = 15996, [264137] = 18645, [264138] = 18587, [264139] = 18232, [264140] = 18631,
  [264141] = 10548, [264142] = 21277, [264143] = 15087, [264144] = 18258, [264145] = 15053,
  [264146] = 15094, [264147] = 15084, [264148] = 15075, [264149] = 15080, [264150] = 15092,
  [264151] = 15071, [264152] = 14130, [264153] = 14046, [264154] = 13864, [264155] = 10036,
  [264156] = 14108, [264157] = 22251, [264158] = 10025, [264159] = 14141, [264160] = 21340,
}

-- Writs whose quest ID doesn't follow the offset (ForeverCourier 1.10.2's data).
ns.Data.WRIT_QUEST_IDS = { [264011] = 94004 }
