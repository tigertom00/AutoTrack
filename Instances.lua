-------------------------------------------------------------------------------
--  AutoTrack: what to track in each dungeon and raid.
--
--  Classic instances: the type with the largest share of the enemies' total
--  health (spawns and health from the CMaNGOS classic database), since that is
--  where most of your damage goes. New Forever instances: the types of their
--  mobs on Wowhead; how many of each there are isn't known, so those are a
--  bit less certain.
--
--  [instance ID] = {
--      best = creature type,
--      also = { { type, "what it is good for" }, ... },  -- most useful first
--      note = "text",                                    -- instead of / besides best
--      maps = { [uiMapID] = { name =, best =, also = } } -- wings and floors
--  }
-------------------------------------------------------------------------------
local _, ns = ...

local HUMANOID = { best = "Humanoid" }

local DM_EAST = { name = "Dire Maul East", best = "Elemental",
    also = { { "Demon", "satyrs, imps, Zevrim, Alzzin" } } }
local DM_WEST = { name = "Dire Maul West", best = "Elemental",
    also = { { "Undead", "ghosts, Kalendris, Illyanna" }, { "Demon", "Immol'thar" }, { "Humanoid", "Prince Tortheldrin" } } }
local DM_NORTH = { name = "Dire Maul North", best = "Humanoid",
    also = { { "Beast", "mastiffs, Carrion Swarmers" } } }

ns.INSTANCES = {
    -- Classic dungeons
    [389] = { best = "Humanoid", also = { { "Elemental", "Molten Elementals" }, { "Beast", "Earthborers" } } }, -- Ragefire Chasm
    [43] = { best = "Beast", also = { { "Humanoid", "Druids of the Fang and most bosses" }, { "Elemental", "shamblers, Verdan" } } }, -- Wailing Caverns
    [36] = HUMANOID, -- The Deadmines
    [33] = { best = "Humanoid", also = { { "Undead", "ghosts, Silverlaine, Springvale" }, { "Beast", "worgs, Fenrus" } } }, -- Shadowfang Keep
    [48] = { best = "Humanoid", also = { { "Beast", "crustaceans, Ghamoo-ra, Serra'kis" }, { "Demon", "Fallenroot satyrs" } } }, -- Blackfathom Deeps
    [34] = HUMANOID, -- The Stockade
    [90] = { best = "Humanoid", note = "The robots are Mechanical: no Track spell for those." }, -- Gnomeregan
    [47] = { best = "Humanoid", also = { { "Beast", "boars, bats, Agathelos" } } }, -- Razorfen Kraul
    [129] = { best = "Undead", also = { { "Humanoid", "Death's Head casters, Plaguemaw" } } }, -- Razorfen Downs
    [189] = { best = "Humanoid", maps = { -- Scarlet Monastery
        [302] = { name = "Scarlet Monastery Graveyard", best = "Undead", also = { { "Humanoid", "Scarlets, Vishas" } } },
        [303] = { name = "Scarlet Monastery Library", best = "Humanoid", also = { { "Beast", "Tracking Hounds" } } },
        [304] = { name = "Scarlet Monastery Armory", best = "Humanoid" },
        [305] = { name = "Scarlet Monastery Cathedral", best = "Humanoid", also = { { "Undead", "Fairbanks" } } },
    } },
    [70] = { best = "Humanoid", also = { { "Giant", "Ironaya, Archaedas" }, { "Elemental", "stone keepers" }, { "Beast", "scorpids, bats" } } }, -- Uldaman
    [209] = { best = "Humanoid", also = { { "Beast", "scarabs, basilisks, Gahz'rilla" }, { "Undead", "Theka, Nekrum" } } }, -- Zul'Farrak
    [349] = { best = "Demon", also = { { "Elemental", "Deeprot, Noxxion" } }, maps = { -- Maraudon
        [281] = { name = "Maraudon, inner part", best = "Beast",
            also = { { "Giant", "Primordial Behemoths, Landslide" }, { "Elemental", "Princess Theradras" } } },
    } },
    [109] = { best = "Dragonkin", also = { { "Undead", "undead Atal'ai, the six trolls upstairs" }, { "Humanoid", "Atal'ai, Jammal'an" }, { "Beast", "worms" } } }, -- Sunken Temple
    [230] = { best = "Humanoid", also = { { "Elemental", "fireguards, golems, Incendius" }, { "Demon", "Bloodhounds" }, { "Giant", "Bael'Gar, Magmus" } } }, -- Blackrock Depths
    [229] = { best = "Humanoid", also = { { "Dragonkin", "Upper: Rage Talon, Gyth, Drakkisath; Lower: Wyrmthalak" }, { "Beast", "worgs, spiders, The Beast" } } }, -- Blackrock Spire
    [329] = { best = "Undead", also = { { "Humanoid", "Crimson or Thuzadin" } }, maps = { -- Stratholme
        [317] = { name = "Stratholme, living side", best = "Undead", also = { { "Humanoid", "the Scarlet (Crimson) part" }, { "Demon", "Balnazzar" } } },
        [318] = { name = "Stratholme, undead side", best = "Undead", also = { { "Humanoid", "Thuzadin casters, Maleki" } } },
    } },
    [289] = { best = "Undead", also = { { "Humanoid", "students and casters, Gandling" } } }, -- Scholomance
    [429] = { note = "North: Humanoids. East and West: Elementals.", maps = { -- Dire Maul
        [235] = DM_NORTH,
        [236] = DM_WEST, [237] = DM_WEST, [238] = DM_WEST,
        [239] = DM_EAST, [240] = DM_EAST,
    } },

    -- New Forever dungeons
    [3065] = { best = "Humanoid", also = { { "Undead", "ghosts, Faldrim" }, { "Elemental", "golems, Magmatus, Plunder" } } }, -- Hall of Thanes
    [2999] = { best = "Undead", also = { { "Beast", "spiders, Witherfang" } } }, -- Ruins of Lordaeron
    [2998] = { best = "Beast", also = { { "Humanoid", "Dragonmaw" }, { "Elemental", "Highland Horror, Relic Guardian" } } }, -- Excavation Site
    [2959] = { best = "Elemental", also = { { "Undead", "risen and fallen" }, { "Humanoid", "Atrexis, Lyn" }, { "Giant", "Fel Ancient" }, { "Demon", "Mana Devourer" } } }, -- City of Dalaran
    [2970] = { best = "Humanoid", also = { { "Undead", "risen, Zul'Alai" }, { "Beast", "crabs, frenzies" }, { "Elemental", "Deathless Marrow" } } }, -- The Drowned City
    [3039] = HUMANOID, -- Krol'dok Stronghold
    [2994] = { best = "Humanoid", also = { { "Dragonkin", "Blazeroar" }, { "Beast", "hounds" } } }, -- Alcaz Prison
    [2974] = { best = "Humanoid", also = { { "Demon", "Legashi, Impaan, Varrox" }, { "Beast", "Withermaw, Bloodmane, Behemoth" }, { "Undead", "Bonesnout" }, { "Elemental", "Unbound Spirit" } } }, -- Blackmaw Hold
    [3001] = { best = "Beast", also = { { "Elemental", "tar, Azurepetal plants" }, { "Giant", "Nanaya" } } }, -- Shaper's Terrace

    -- Raids
    [3052] = { best = "Humanoid", also = { { "Beast", "spiders, Chillhowl, Khalith" }, { "Demon", "Ravus and Darlissa, Umbrinoth" }, { "Elemental", "Well of Sorrow" }, { "Giant", "Amethrax" }, { "Undead", "spirits" } } }, -- The Barrow Deeps
    [2981] = { best = "Humanoid", also = { { "Giant", "Basaltus, giants" }, { "Elemental", "Old Gloomlurker, Ancient of Decay" }, { "Undead", "Gharalis, Kathris" }, { "Dragonkin", "Nythus" }, { "Beast", "Stormwraith" } } }, -- Hyjal Summit
    [249] = { best = "Dragonkin" }, -- Onyxia's Lair
    [409] = { best = "Elemental", also = { { "Giant", "Molten Giants, Golemagg" }, { "Beast", "core hounds, Magmadar" }, { "Humanoid", "Flamewakers and their bosses" } } }, -- Molten Core
    [469] = { best = "Dragonkin", also = { { "Humanoid", "Blackwing technicians, warlocks" } } }, -- Blackwing Lair
    [309] = { best = "Humanoid", also = { { "Beast", "panthers, tigers, bats, raptors" } } }, -- Zul'Gurub
    [509] = { none = true, note = "Most enemies here are silithid and qiraji: no Track spell for those." }, -- Ruins of Ahn'Qiraj
    [531] = { none = true, note = "Most enemies here are silithid and qiraji: no Track spell for those." }, -- Temple of Ahn'Qiraj
    [533] = { best = "Undead", also = { { "Beast", "spider wing, bats, maggots" }, { "Humanoid", "cultists and acolytes" } } }, -- Naxxramas
}
