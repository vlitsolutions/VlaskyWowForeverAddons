-- Waylaid Crates. A dropped "Waylaid Crate" becomes a typed crate when you read its label
-- ("Waylaid Crate: Expert Fabrics"). Fill it with ONE complete bundle from its list and it turns
-- into a bind-on-pickup Sealed crate, which you hand in at the camp for Merchant's Favor and silver.
--
-- Seed data: Method.gg, Conquest Capped and outof.games WoW: Forever guides (Nov 2026).
-- Favor per crate (player reports): gathered goods 5/10/15/20, crafted goods 10/20/30/40 by tier.
-- Artisan values are not confirmed yet. Silver paid is half the Favor amount, in silver.
-- Modules/Crates.lua replaces these with what your own turn-ins paid.
local _, ns = ...

ns.Data.CRATE_PREFIX = "Waylaid Crate: "
ns.Data.CRATE_TIERS = { "Apprentice", "Journeyman", "Expert", "Artisan" }
ns.Data.CRATE_FAVOR = {
  gathered = { 5, 10, 15, 20 },
  crafted = { 10, 20, 30, 40 },
}
ns.Data.CRATE_FAVOR_CONFIRMED = { true, true, true, false }

local crates = {}
ns.Data.Crates = crates

-- tier (1-4), short name, goods kind, group, required level, { {item, qty}, ... }
-- A bundle marked unusable is listed but never suggested (players report the crate refuses it).
local function C(tier, short, kind, group, level, options)
  local opts = {}
  for i, o in ipairs(options) do opts[i] = { name = o[1], qty = o[2], unusable = o.unusable } end
  crates[#crates + 1] = {
    key = short:gsub("[^%w]", ""),
    short = short,
    name = ns.Data.CRATE_PREFIX .. short,
    tier = tier,
    kind = kind,
    group = group,
    level = level,
    options = opts,
  }
end

-- Apprentice (level 10)
C(1, "Apprentice Herbs", "gathered", "Herbs", 10, { {"Peacebloom", 20}, {"Silverleaf", 20}, {"Earthroot", 10}, {"Mageroyal", 10}, {"Briarthorn", 10} })
C(1, "Apprentice Ore", "gathered", "Ore", 10, { {"Copper Ore", 20}, {"Tin Ore", 20} })
C(1, "Apprentice Ingots", "crafted", "Ingots", 10, { {"Copper Bar", 20}, {"Tin Bar", 20}, {"Bronze Bar", 10} })
C(1, "Apprentice Textiles", "gathered", "Textiles", 10, { {"Linen Cloth", 40, unusable = true}, {"Light Leather", 20} })
C(1, "Apprentice Fabrics", "crafted", "Fabrics", 10, { {"Cured Light Hide", 2}, {"Bolt of Linen Cloth", 20} })
C(1, "Apprentice Parts", "crafted", "Parts", 10, { {"Handful of Copper Bolts", 16}, {"Copper Tube", 16}, {"Copper Modulator", 4} })
C(1, "Apprentice Curiosities", "gathered", "Curiosities", 10, { {"Strange Dust", 20}, {"Greater Magic Essence", 4}, {"Small Glimmering Shard", 6}, {"Large Glimmering Shard", 2} })

-- Journeyman (level 10)
C(2, "Journeyman Herbs", "gathered", "Herbs", 10, { {"Stranglekelp", 10}, {"Bruiseweed", 10}, {"Wild Steelbloom", 10}, {"Grave Moss", 10}, {"Kingsblood", 10} })
C(2, "Journeyman Ore", "gathered", "Ore", 10, { {"Silver Ore", 10}, {"Iron Ore", 20} })
C(2, "Journeyman Ingots", "crafted", "Ingots", 10, { {"Silver Bar", 10}, {"Iron Bar", 20} })
C(2, "Journeyman Textiles", "gathered", "Textiles", 10, { {"Wool Cloth", 20}, {"Silk Cloth", 40}, {"Medium Leather", 20} })
C(2, "Journeyman Fabrics", "crafted", "Fabrics", 10, { {"Bolt of Woolen Cloth", 6}, {"Bolt of Silk Cloth", 10}, {"Cured Medium Hide", 2} })
C(2, "Journeyman Parts", "crafted", "Parts", 10, { {"Bronze Tube", 8}, {"Whirring Bronze Gizmo", 7}, {"Bronze Framework", 4}, {"Gold Power Core", 45} })
C(2, "Journeyman Curiosities", "gathered", "Curiosities", 10, { {"Soul Dust", 20}, {"Greater Astral Essence", 4}, {"Small Glowing Shard", 6}, {"Large Glowing Shard", 2} })

-- Expert (level 20)
C(3, "Earthly Expert Herbs", "gathered", "Herbs", 20, { {"Liferoot", 20}, {"Fadeleaf", 10}, {"Goldthorn", 10}, {"Khadgar's Whisker", 10} })
C(3, "Flowering Expert Herbs", "gathered", "Herbs", 20, { {"Wintersbite", 10}, {"Firebloom", 10}, {"Purple Lotus", 20}, {"Arthas' Tears", 10} })
C(3, "Expert Ore", "gathered", "Ore", 20, { {"Gold Ore", 10}, {"Mithril Ore", 20} })
C(3, "Expert Ingots", "crafted", "Ingots", 20, { {"Mithril Bar", 20}, {"Steel Bar", 15}, {"Gold Bar", 10} })
C(3, "Expert Textiles", "gathered", "Textiles", 20, { {"Mageweave Cloth", 40}, {"Heavy Leather", 20} })
C(3, "Expert Fabrics", "crafted", "Fabrics", 20, { {"Bolt of Mageweave", 8}, {"Cured Heavy Hide", 2} })
C(3, "Expert Parts", "crafted", "Parts", 20, { {"Iron Strut", 8}, {"Mithril Tube", 5}, {"Unstable Trigger", 12}, {"Mithril Casing", 5} })
C(3, "Expert Curiosities", "gathered", "Curiosities", 20, { {"Vision Dust", 20}, {"Greater Mystic Essence", 4}, {"Small Radiant Shard", 6}, {"Large Radiant Shard", 2} })

-- Artisan (level 35)
C(4, "Earthly Artisan Herbs", "gathered", "Herbs", 35, { {"Golden Sansam", 10}, {"Sungrass", 20}, {"Blindweed", 10}, {"Ghost Mushroom", 10}, {"Gromsblood", 10} })
C(4, "Flowering Artisan Herbs", "gathered", "Herbs", 35, { {"Dreamfoil", 20}, {"Mountain Silversage", 20}, {"Plaguebloom", 20}, {"Icecap", 20} })
C(4, "Artisan Ore", "gathered", "Ore", 35, { {"Truesilver Ore", 10}, {"Thorium Ore", 20}, {"Dark Iron Ore", 20} })
C(4, "Artisan Ingots", "crafted", "Ingots", 35, { {"Dark Iron Bar", 2}, {"Truesilver Bar", 10}, {"Thorium Bar", 20} })
C(4, "Artisan Textiles", "gathered", "Textiles", 35, { {"Runecloth", 40}, {"Thick Leather", 20}, {"Rugged Leather", 20} })
C(4, "Artisan Fabrics", "crafted", "Fabrics", 35, { {"Bolt of Runecloth", 8}, {"Cured Thick Hide", 2} })
C(4, "Artisan Parts", "crafted", "Parts", 35, { {"Thorium Widget", 5}, {"Truesilver Transformer", 5}, {"Thorium Tube", 2} })
C(4, "Artisan Curiosities", "gathered", "Curiosities", 35, { {"Dream Dust", 20}, {"Greater Nether Essence", 4}, {"Small Brilliant Shard", 6}, {"Large Brilliant Shard", 2} })

for _, crate in ipairs(crates) do
  crate.guideFavor = ns.Data.CRATE_FAVOR[crate.kind][crate.tier]
  crate.guideConfirmed = ns.Data.CRATE_FAVOR_CONFIRMED[crate.tier]
  crate.favor = crate.guideFavor
  crate.favorConfirmed = crate.guideConfirmed
  crate.silver = crate.favor * 50 -- copper
end
