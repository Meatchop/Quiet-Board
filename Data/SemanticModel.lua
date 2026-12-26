local _, QB = ...

-- QuietBoard Pre-Trained Hybrid Semantic Model
-- Schema compatible with Tools/train_model.py (can be regenerated from real WoWChatLog.txt)
--
-- Dimensions (24 latent semantic axes, quantized -100..100):
--   1: Raid / Bosses          2: Dungeon / 5-man       3: Tank role
--   4: Healer role            5: Commercial / Paid     6: Warlock Summon / Taxi
--   7: Mage Portal / Food     8: Enchanting / Glows    9: Lockbox / Picklock
--  10: Crafting / Profs      11: Guild Recruitment    12: World Buffs / Layers
--  13: Item Trade / AH       14: Offer (WTS / LFW)    15: Seek (WTB / LF)
--  16: Group LFM / Spots     17: Loot Rules           18: Schedule / Times
--  19: Locations / Cities    20: Gear / Enchants/Mats 21: Forever Raids
--  22: Forever Dungeons      23: Casual / Social      24: Hardcore / PvP

local Model = {
    version = "1.0-bootstrap-forever",
    dim = 24,
    scale = 100,
}

QB.SemanticModel = Model

---------------------------------------------------------------------------
-- Per-category logistic biases, decision thresholds, and vector blend alpha
---------------------------------------------------------------------------

Model.biases = {
    raids      = -2.15,
    dungeons   = -2.05,
    services   = -2.55,
    summons    = -2.15,
    enchanting = -2.15,
    lockboxes  = -2.25,
    crafting   = -2.25,
    guilds     = -2.25,
    buffs      = -2.25,
    trade      = -2.10,
}

Model.thresholds = {
    raids      = 0.52,
    dungeons   = 0.52,
    services   = 0.55,
    summons    = 0.52,
    enchanting = 0.52,
    lockboxes  = 0.52,
    crafting   = 0.54,
    guilds     = 0.54,
    buffs      = 0.52,
    trade      = 0.54,
}

Model.alpha = {
    raids      = 1.65,
    dungeons   = 1.60,
    services   = 1.70,
    summons    = 1.65,
    enchanting = 1.65,
    lockboxes  = 1.65,
    crafting   = 1.50,
    guilds     = 1.65,
    buffs      = 1.55,
    trade      = 1.45,
}

---------------------------------------------------------------------------
-- Sparse Multi-Label Linear Weights (words, bigrams, char 3-grams, struct feats)
---------------------------------------------------------------------------

Model.weights = {
    raids = {
        -- Forever raids & direct raid anchors
        ["barrow"] = 2.6, ["barrow_deeps"] = 3.2, ["barow"] = 2.2,
        ["onyxia"] = 2.8, ["ony"] = 2.4, ["onyx"] = 2.1, ["nixia"] = 2.2,
        ["hyjal"] = 2.8, ["hyjal_summit"] = 3.2, ["summit"] = 1.5, ["mt_hyjal"] = 2.6,
        ["molten_core"] = 2.8, ["blackwing"] = 2.6, ["bwl"] = 2.2,
        ["raid"] = 1.5, ["raids"] = 1.2, ["pug"] = 1.2, ["fresh"] = 0.8,
        ["__raid_anchor"] = 3.0, ["__has_loot_rule"] = 1.3, ["__is_lfm"] = 0.9,
        ["sr"] = 1.1, ["2sr"] = 1.4, ["3sr"] = 1.4, ["msos"] = 1.1, ["gdkp"] = 1.4,
        ["attuned"] = 1.1, ["consumes"] = 0.8, ["wbuffs"] = 0.8,
        -- Char 3-grams for typo tolerance
        ["#bar"] = 0.5, ["#ony"] = 0.8, ["#hyj"] = 0.9, ["#sum"] = 0.3,
        -- Negative disambiguators (prevent guild ads or Ony head buff calls from becoming Raids)
        ["recruiting"] = -4.5, ["recruit"] = -3.5, ["recruitment"] = -4.0, ["guild"] = -3.0,
        ["__guild_tag"] = -3.2, ["__has_schedule"] = -1.8, ["discord"] = -1.8, ["roster"] = -2.2,
        ["head"] = -1.4, ["dropping"] = -1.8, ["buff"] = -1.2,
    },

    dungeons = {
        ["__dungeon_anchor"] = 2.9, ["dungeon"] = 1.8, ["dungeons"] = 1.6,
        ["__is_lfm"] = 1.1, ["__chan_lfg"] = 0.6, ["lfg"] = 1.1,
        ["tank"] = 0.7, ["heal"] = 0.6, ["healer"] = 0.6, ["heals"] = 0.6, ["dps"] = 0.8,
        ["full_run"] = 1.2, ["quest_run"] = 1.1, ["xp_run"] = 1.0, ["cleave"] = 1.0,
        ["spellcleave"] = 1.3, ["meleecleave"] = 1.3, ["aow"] = 0.5, ["aoe"] = 0.7,
        ["strat"] = 2.2, ["scholo"] = 2.4, ["brd"] = 2.4, ["ubrs"] = 2.4, ["lbrs"] = 2.4,
        ["dme"] = 2.2, ["dmw"] = 2.2, ["dmn"] = 2.2, ["dmt"] = 2.0,
        ["mara"] = 2.2, ["zf"] = 2.2, ["ulda"] = 2.2, ["sm"] = 1.6, ["rfk"] = 2.2, ["rfd"] = 2.2,
        ["sfk"] = 2.2, ["bfd"] = 2.2, ["rfc"] = 2.2, ["stocks"] = 2.2, ["gnomer"] = 2.2,
        ["deadmines"] = 2.4, ["wailing"] = 2.0, ["sunken"] = 2.0,
        -- Forever custom dungeons
        ["thanes"] = 2.4, ["lordaeron"] = 2.2, ["excavation"] = 2.2, ["exca"] = 2.2,
        ["dalaran"] = 2.0, ["drowned"] = 2.2, ["kroldok"] = 2.5, ["alcaz"] = 2.5,
        ["blackmaw"] = 2.5, ["shapers"] = 2.4, ["terrace"] = 1.8,
        -- Negative disambiguators
        ["__raid_anchor"] = -1.4, ["recruiting"] = -1.6, ["__guild_tag"] = -1.0,
        ["summon"] = -1.0, ["portal"] = -1.0,
    },

    services = {
        -- Role + Commercial/Hire synergy (strictly separated from unpaid LFM)
        ["for_hire"] = 3.1, ["hire"] = 2.2, ["tank_service"] = 3.4, ["heal_service"] = 3.4,
        ["healer_service"] = 3.4, ["tanking_service"] = 3.4, ["service"] = 1.3, ["services"] = 1.2,
        ["pocket_heal"] = 2.8, ["pocket_healer"] = 2.8, ["pocket_tank"] = 2.8,
        ["rent_a"] = 2.4, ["merc"] = 1.8, ["mercenary"] = 2.0,
        ["wts_tank"] = 3.2, ["wts_tanking"] = 3.2, ["wts_heal"] = 3.2, ["wts_heals"] = 3.2, ["wts_healer"] = 3.2,
        ["wtb_tank"] = 3.0, ["wtb_heal"] = 3.0, ["wtb_healer"] = 3.0,
        ["selling_tank"] = 3.0, ["selling_heal"] = 3.0, ["tank_runs"] = 2.4, ["heal_runs"] = 2.4,
        ["tanking_dungeons"] = 2.4, ["healing_dungeons"] = 2.4, ["tanking"] = 1.3, ["healing"] = 1.2,
        ["tank"] = 0.8, ["healer"] = 0.9, ["heals"] = 0.6, ["prot"] = 0.8, ["resto"] = 0.7, ["holy"] = 0.5,
        ["lfw"] = 1.1, ["__has_gold"] = 1.4, ["fee"] = 1.5, ["entrance_fee"] = 2.4,
        ["unneeded"] = 2.0, ["greed_loot"] = 2.2, ["unneeded_loot"] = 2.2,
        ["1st_orb"] = 2.1, ["first_orb"] = 2.1, ["orb_hr"] = 1.8, ["orbs_hr"] = 1.8,
        ["paying"] = 1.6, ["will_pay"] = 1.9, ["tipping"] = 1.5, ["per_run"] = 1.8,
        ["geared"] = 0.6, ["fast"] = 0.4,
        ["__class_warrior"] = 0.35, ["__class_priest"] = 0.35, ["__class_paladin"] = 0.35,
        ["__class_druid"] = 0.35, ["__class_shaman"] = 0.35,
        -- Strong negative guard against normal unpaid group LFM and unrelated services
        ["__is_lfm"] = -1.65, ["dps"] = -0.9, ["summon"] = -1.4, ["portal"] = -1.4,
        ["lockbox"] = -1.8, ["enchant"] = -1.6, ["recruiting"] = -2.0,
    },

    summons = {
        ["summon"] = 2.8, ["summons"] = 2.8, ["summ"] = 2.5, ["summs"] = 2.5, ["summoning"] = 2.7,
        ["taxi"] = 2.6, ["clicker"] = 2.4, ["clickers"] = 2.4, ["warlock_taxi"] = 3.0,
        ["portal"] = 2.8, ["portals"] = 2.8, ["port"] = 2.2, ["ports"] = 2.3,
        ["water"] = 1.7, ["food"] = 1.3, ["mage_water"] = 2.6, ["mage_port"] = 2.8, ["mage_portal"] = 2.8,
        ["teleport"] = 1.8, ["wuber"] = 2.4,
        ["booty_bay"] = 1.3, ["bb"] = 0.9, ["felwood"] = 1.1, ["songflower"] = 0.8,
        ["winterspring"] = 1.1, ["tanaris"] = 1.2, ["gadgetzan"] = 1.1, ["silithus"] = 1.1,
        ["epl"] = 1.3, ["wpl"] = 1.3, ["darn"] = 1.0,
        ["stormwind"] = 0.8, ["ironforge"] = 0.8, ["darnassus"] = 0.9, ["orgrimmar"] = 0.8,
        ["undercity"] = 0.9, ["thunder_bluff"] = 0.9, ["tb"] = 0.7, ["uc"] = 0.8, ["sw"] = 0.6, ["if"] = 0.5, ["org"] = 0.6,
        ["__class_warlock"] = 0.75, ["__class_mage"] = 0.75, ["__has_gold"] = 0.5,
        ["#sum"] = 0.9, ["#por"] = 0.8, ["#tax"] = 0.7,
        ["recruiting"] = -1.8, ["__guild_tag"] = -1.2, ["__is_lfm"] = -0.8,
    },

    enchanting = {
        ["enchant"] = 2.7, ["enchants"] = 2.7, ["enchanting"] = 2.8, ["enchanter"] = 2.8,
        ["ench"] = 2.6, ["encha"] = 2.4, ["enchnter"] = 2.4,
        ["__link_enchant"] = 3.4,
        ["crusader"] = 2.7, ["crus"] = 2.2, ["fiery"] = 2.5, ["lifestealing"] = 2.6,
        ["spellpower"] = 2.4, ["spell_power"] = 2.4, ["healing_power"] = 2.4,
        ["spellblasting"] = 2.6, ["2h_spellblasting"] = 2.8, ["insight"] = 1.6, ["rev"] = 1.4,
        ["neck_enchants"] = 2.6, ["4_chest"] = 2.2, ["2h_agi"] = 2.2, ["speed"] = 1.4,
        ["15_agi"] = 2.4, ["25_agi"] = 2.4, ["15agi"] = 2.4, ["25agi"] = 2.4,
        ["iron_counterweight"] = 1.2, ["glow"] = 1.7, ["weapon_glow"] = 2.5,
        ["bracer"] = 0.9, ["boots"] = 0.6, ["gloves"] = 0.6, ["cloak"] = 0.6, ["chest"] = 0.5,
        ["minor_speed"] = 2.2, ["stats"] = 0.9, ["4_stats"] = 2.2, ["9_str"] = 2.0, ["7_agi"] = 2.0,
        ["300"] = 0.7, ["lfw"] = 0.8, ["mats"] = 0.7, ["your_mats"] = 1.2, ["my_mats"] = 1.2,
        ["#enc"] = 1.1, ["#cru"] = 0.8,
        ["recruiting"] = -1.8, ["__is_lfm"] = -1.2,
    },

    lockboxes = {
        ["lockbox"] = 3.2, ["lockboxes"] = 3.2, ["junkbox"] = 3.1, ["junkboxes"] = 3.1,
        ["lockpick"] = 3.2, ["lockpicking"] = 3.2, ["lockpicker"] = 3.2, ["picklock"] = 3.1,
        ["open_box"] = 2.7, ["open_boxes"] = 2.7, ["opening_boxes"] = 2.8, ["opening_lockboxes"] = 3.2,
        ["opening_all"] = 2.4, ["all_boxes"] = 2.6, ["thorium"] = 1.1,
        ["locked_box"] = 2.8, ["locked_chest"] = 2.6, ["strongbox"] = 2.6, ["footlocker"] = 2.4,
        ["box"] = 1.0, ["boxes"] = 1.4, ["lp"] = 1.6, ["rogue"] = 1.1,
        ["eternium"] = 1.2, ["thorium_lockbox"] = 3.2, ["mithril_lockbox"] = 3.2, ["iron_lockbox"] = 3.0,
        ["300"] = 0.7, ["lfw"] = 0.8, ["__class_rogue"] = 1.0,
        ["#loc"] = 1.1, ["#box"] = 0.9, ["#pic"] = 0.6,
        ["recruiting"] = -1.8, ["__is_lfm"] = -1.2,
    },

    crafting = {
        ["lfw"] = 1.5, ["craft"] = 2.2, ["crafting"] = 2.4, ["crafter"] = 2.4,
        ["blacksmith"] = 2.6, ["blacksmithing"] = 2.6, ["bs"] = 1.8,
        ["leatherworker"] = 2.6, ["leatherworking"] = 2.6, ["lw"] = 1.8,
        ["dragonscale"] = 2.4, ["dawn_armor"] = 2.4, ["timbermaw_tunic"] = 2.4, ["timbermaw"] = 1.2,
        ["armor"] = 0.6, ["tunic"] = 0.6,
        ["tailor"] = 2.6, ["tailoring"] = 2.6,
        ["alchemist"] = 2.6, ["alchemy"] = 2.6, ["alch"] = 2.2, ["transmute"] = 2.5, ["xmute"] = 2.5, ["arcanite"] = 1.8,
        ["engineer"] = 2.4, ["engineering"] = 2.4, ["engi"] = 2.0,
        ["jewelcrafting"] = 2.4, ["jc"] = 1.6,
        ["lionheart"] = 2.6, ["titanic"] = 2.2, ["hide_of"] = 2.0, ["devilsaur"] = 2.0,
        ["mooncloth"] = 2.0, ["flask"] = 1.8, ["your_mats"] = 1.6, ["mats"] = 1.2, ["tip"] = 0.7,
        ["__link_spell"] = 2.4, ["300"] = 0.8,
        ["#cra"] = 0.8, ["#smi"] = 0.7, ["#alc"] = 0.8, ["#tai"] = 0.8,
        ["enchant"] = -1.2, ["lockbox"] = -1.5, ["recruiting"] = -1.8, ["__is_lfm"] = -1.2,
    },

    guilds = {
        ["__guild_tag"] = 2.7, ["guild"] = 1.9, ["recruiting"] = 3.0, ["recruit"] = 2.4,
        ["recruitment"] = 2.8, ["is_recruiting"] = 3.2, ["now_recruiting"] = 3.2,
        ["growing_guild"] = 3.0, ["seeking"] = 1.7, ["veteran"] = 1.1, ["wpvp"] = 1.6,
        ["battlegrounds"] = 1.2, ["oce"] = 1.6, ["aus"] = 1.4, ["relaxed"] = 1.2, ["vibe"] = 1.2,
        ["all_levels"] = 2.2, ["levels_welcome"] = 2.2, ["community"] = 1.3,
        ["members"] = 1.5, ["raiders"] = 1.6, ["roster"] = 2.1, ["core_spot"] = 2.4, ["core_spots"] = 2.4,
        ["raid_team"] = 2.3, ["raid_times"] = 2.3, ["raid_days"] = 2.3,
        ["leveling_guild"] = 3.0, ["casual_guild"] = 3.0, ["social_guild"] = 3.0,
        ["hardcore_guild"] = 2.8, ["new_guild"] = 2.6, ["guild_bank"] = 2.0,
        ["casual"] = 1.1, ["social"] = 1.1, ["friendly"] = 1.0, ["semi_hc"] = 1.9, ["semihc"] = 1.9,
        ["hardcore"] = 1.2, ["discord"] = 1.3, ["apply"] = 1.4, ["pst_for"] = 1.0,
        ["__has_schedule"] = 1.5,
        ["#rec"] = 1.0, ["#gui"] = 1.0, ["#ros"] = 0.7,
        ["wts"] = -1.5, ["wtb"] = -1.5, ["lfw"] = -1.5,
    },

    buffs = {
        ["layer"] = 2.7, ["layers"] = 2.6, ["layer_1"] = 2.8, ["layer_2"] = 2.8, ["layer_3"] = 2.8,
        ["inv_layer"] = 3.0, ["layer_inv"] = 3.0, ["layer_swap"] = 3.0,
        ["wbuff"] = 2.8, ["wbuffs"] = 2.8, ["world_buff"] = 3.0, ["world_buffs"] = 3.0,
        ["head"] = 1.8, ["ony_head"] = 3.2, ["nef_head"] = 3.2, ["rend"] = 1.6, ["wcb"] = 2.8,
        ["dropping"] = 2.2, ["drop"] = 1.4, ["head_drop"] = 3.0, ["buff_drop"] = 3.0,
        ["songflower"] = 2.4, ["dmf"] = 2.4, ["darkmoon"] = 2.4, ["zg_buff"] = 2.8, ["heart"] = 1.0,
        ["popping"] = 1.8, ["reset"] = 1.0, ["timer"] = 1.3, ["mins"] = 0.6,
        ["#lay"] = 1.0, ["#buf"] = 0.9,
        ["wts"] = -1.0, ["recruiting"] = -1.8, ["__is_lfm"] = -0.8,
    },

    trade = {
        ["wts"] = 2.4, ["wtb"] = 2.4, ["wtt"] = 2.4, ["selling"] = 1.9, ["buying"] = 1.9,
        ["__wtb_short"] = 2.4, ["__wts_short"] = 2.4,
        ["__link_item"] = 2.3, ["__chan_trade"] = 0.6, ["__has_gold"] = 0.8,
        ["cod"] = 1.8, ["ah"] = 1.5, ["cheap"] = 0.8, ["stack"] = 1.6, ["stacks"] = 1.6,
        ["bulk"] = 1.5, ["boe"] = 2.0, ["boes"] = 1.8, ["recipe"] = 1.8, ["pattern"] = 1.7,
        ["plans"] = 1.7, ["formula"] = 1.6, ["schematic"] = 1.7, ["flask"] = 1.1, ["lotus"] = 1.6,
        ["arcane_crystal"] = 2.2, ["righteous_orb"] = 2.0, ["herb"] = 1.4, ["herbs"] = 1.4, ["ore"] = 1.4,
        ["#wts"] = 0.8, ["#wtb"] = 0.8,
        -- Suppress trade tag when it's clearly a specialized service or raid/guild
        ["summon"] = -1.6, ["portal"] = -1.6, ["lockbox"] = -1.8, ["enchant"] = -1.4,
        ["for_hire"] = -1.8, ["recruiting"] = -2.2, ["__is_lfm"] = -1.5,
    },
}

---------------------------------------------------------------------------
-- Intent Classifier Weights (OFFER / SEEK / GROUP_LFM / RECRUIT / ANNOUNCE)
---------------------------------------------------------------------------

Model.intentWeights = {
    OFFER = {
        ["wts"] = 3.0, ["__wts_short"] = 3.0, ["lfw"] = 3.0, ["selling"] = 2.8, ["for_hire"] = 3.2, ["hire"] = 2.2,
        ["offering"] = 2.4, ["opening"] = 2.0, ["summoning"] = 2.2, ["making"] = 1.5,
        ["your_mats"] = 2.2, ["my_mats"] = 2.0, ["tips"] = 1.6, ["tip"] = 1.2,
        ["free"] = 1.2, ["300"] = 1.0, ["clickers"] = 1.8, ["ready_now"] = 1.5,
        ["wtb"] = -3.0, ["lf"] = -1.5, ["lfm"] = -2.2, ["recruiting"] = -2.0,
    },
    SEEK = {
        ["wtb"] = 3.2, ["__wtb_short"] = 3.2, ["buying"] = 2.8, ["lf"] = 2.0, ["looking_for"] = 2.2,
        ["need"] = 1.6, ["paying"] = 2.2, ["will_pay"] = 2.4, ["tipping"] = 2.2,
        ["anyone"] = 1.6, ["can_someone"] = 2.0, ["who_can"] = 2.0,
        ["wts"] = -3.0, ["lfw"] = -3.0, ["selling"] = -2.8, ["__is_lfm"] = -1.4, ["recruiting"] = -2.0,
    },
    GROUP_LFM = {
        ["__is_lfm"] = 3.0, ["lfm"] = 3.0, ["lf1m"] = 3.2, ["lf2m"] = 3.2, ["lf3m"] = 3.2,
        ["lfg"] = 2.4, ["__raid_anchor"] = 1.5, ["__dungeon_anchor"] = 1.5,
        ["__has_loot_rule"] = 1.4, ["dps"] = 1.4, ["fresh"] = 1.2, ["last_spot"] = 2.2,
        ["for_hire"] = -2.8, ["lfw"] = -2.5, ["wts"] = -1.8, ["recruiting"] = -2.0,
    },
    RECRUIT = {
        ["recruiting"] = 3.4, ["recruit"] = 2.8, ["__guild_tag"] = 2.6,
        ["roster"] = 2.2, ["raid_team"] = 2.2, ["members"] = 1.6, ["apply"] = 1.8,
        ["guild"] = 1.6, ["__has_schedule"] = 1.2,
    },
    ANNOUNCE = {
        ["dropping"] = 2.8, ["popping"] = 2.4, ["layer"] = 2.2, ["wbuff"] = 2.4,
        ["head"] = 1.8, ["songflower"] = 2.0, ["dmf"] = 2.0, ["timer"] = 1.6,
    },
}

---------------------------------------------------------------------------
-- Compact 24-Dim Quantized Semantic Vectors (-100..100)
-- Powers semantic classification boost, semantic deduplication of reworded
-- spam, and semantic search inside the browser window.
---------------------------------------------------------------------------

-- Helper to build sparse 24-dim vectors concisely at load time
local function V(pairsTbl)
    local vec = { 0,0,0,0, 0,0,0,0, 0,0,0,0, 0,0,0,0, 0,0,0,0, 0,0,0,0 }
    for idx, val in pairs(pairsTbl) do
        vec[idx] = val
    end
    return vec
end

Model.prototypes = {
    raids      = V({ [1]=95, [16]=55, [17]=65, [21]=85 }),
    dungeons   = V({ [2]=95, [16]=65, [3]=25, [4]=25, [22]=60 }),
    services   = V({ [3]=75, [4]=75, [5]=95, [14]=50 }),
    summons    = V({ [6]=90, [7]=80, [19]=60, [5]=35, [14]=40 }),
    enchanting = V({ [8]=100, [20]=65, [14]=40, [10]=30 }),
    lockboxes  = V({ [9]=100, [14]=40, [5]=25 }),
    crafting   = V({ [10]=100, [20]=65, [14]=45 }),
    guilds     = V({ [11]=100, [18]=60, [23]=45, [24]=35 }),
    buffs      = V({ [12]=100, [19]=40 }),
    trade      = V({ [13]=100, [20]=55, [5]=45, [14]=40, [15]=40 }),
}

Model.vectors = {
    -- Raids & Forever Raids
    raid = V({ [1]=90, [16]=45, [17]=30 }),
    raids = V({ [1]=85, [11]=30 }),
    barrow = V({ [1]=90, [21]=100, [16]=40 }),
    barow = V({ [1]=85, [21]=95, [16]=35 }),
    deeps = V({ [1]=65, [21]=80 }),
    bd = V({ [1]=75, [21]=90 }),
    onyxia = V({ [1]=95, [21]=100, [12]=25 }),
    ony = V({ [1]=90, [21]=95, [12]=30 }),
    onyx = V({ [1]=85, [21]=90 }),
    nixia = V({ [1]=85, [21]=90 }),
    hyjal = V({ [1]=95, [21]=100, [16]=40 }),
    summit = V({ [1]=80, [21]=90 }),
    mc = V({ [1]=80, [21]=60 }),
    bwl = V({ [1]=90, [21]=70 }),
    sr = V({ [1]=50, [17]=95 }),
    ["2sr"] = V({ [1]=60, [17]=100 }),
    msos = V({ [1]=45, [2]=30, [17]=95 }),
    hr = V({ [1]=40, [2]=35, [17]=90 }),
    gdkp = V({ [1]=65, [5]=60, [17]=95 }),
    pug = V({ [1]=75, [16]=65 }),
    fresh = V({ [1]=55, [2]=45, [16]=50 }),

    -- Dungeons & Forever Dungeons
    dungeon = V({ [2]=95, [16]=55 }),
    dungeons = V({ [2]=90, [16]=45 }),
    lfm = V({ [16]=100, [2]=45, [1]=45 }),
    lf1m = V({ [16]=100, [2]=50, [1]=50 }),
    lf2m = V({ [16]=100, [2]=50, [1]=50 }),
    lf3m = V({ [16]=100, [2]=50, [1]=45 }),
    lfg = V({ [16]=90, [2]=70 }),
    dps = V({ [16]=80, [2]=45, [1]=45 }),
    cleave = V({ [2]=85, [16]=65 }),
    strat = V({ [2]=95, [16]=40 }),
    stratholme = V({ [2]=95, [16]=40 }),
    scholo = V({ [2]=95, [16]=40 }),
    scholomance = V({ [2]=95, [16]=40 }),
    brd = V({ [2]=95, [16]=40 }),
    ubrs = V({ [2]=95, [1]=30, [16]=45 }),
    lbrs = V({ [2]=95, [16]=40 }),
    dme = V({ [2]=95 }), dmw = V({ [2]=95 }), dmn = V({ [2]=95 }), dmt = V({ [2]=85, [12]=35 }),
    mara = V({ [2]=90 }), zf = V({ [2]=90 }), ulda = V({ [2]=90 }),
    sm = V({ [2]=85 }), rfk = V({ [2]=90 }), rfd = V({ [2]=90 }),
    sfk = V({ [2]=90 }), bfd = V({ [2]=90 }), rfc = V({ [2]=90 }),
    stocks = V({ [2]=90 }), gnomer = V({ [2]=90 }), deadmines = V({ [2]=95 }),
    thanes = V({ [2]=90, [22]=100 }),
    lordaeron = V({ [2]=90, [22]=100 }),
    excavation = V({ [2]=90, [22]=100 }),
    exca = V({ [2]=90, [22]=100 }),
    dalaran = V({ [2]=85, [22]=95 }),
    drowned = V({ [2]=90, [22]=100 }),
    kroldok = V({ [2]=95, [22]=100 }),
    alcaz = V({ [2]=95, [22]=100 }),
    blackmaw = V({ [2]=95, [22]=100 }),
    shapers = V({ [2]=95, [22]=100 }),
    terrace = V({ [2]=85, [22]=95 }),

    -- Tank & Healer Services
    tank = V({ [3]=100, [2]=25, [1]=20 }),
    tanking = V({ [3]=100, [5]=45, [14]=45 }),
    prot = V({ [3]=95, [5]=20 }),
    bear = V({ [3]=80 }),
    heal = V({ [4]=100, [2]=25, [1]=20 }),
    healer = V({ [4]=100, [2]=20, [1]=20 }),
    heals = V({ [4]=95, [2]=25, [1]=25 }),
    healing = V({ [4]=95, [5]=45, [14]=45 }),
    resto = V({ [4]=90 }),
    holy = V({ [4]=85 }),
    disc = V({ [4]=85 }),
    hire = V({ [5]=100, [14]=75, [3]=35, [4]=35 }),
    service = V({ [5]=95, [14]=65 }),
    services = V({ [5]=95, [14]=65 }),
    merc = V({ [5]=90, [3]=40, [4]=40, [14]=60 }),
    pocket = V({ [5]=85, [4]=55, [3]=45 }),
    fee = V({ [5]=95, [14]=55 }),
    unneeded = V({ [5]=90, [17]=50, [3]=30, [4]=30 }),
    greed = V({ [5]=80, [17]=50 }),
    orb = V({ [5]=65, [17]=55, [13]=35 }),
    orbs = V({ [5]=65, [17]=55, [13]=35 }),
    paying = V({ [5]=90, [15]=85 }),
    pay = V({ [5]=80, [15]=65 }),
    tip = V({ [5]=75, [14]=35, [15]=35 }),
    tips = V({ [5]=75, [14]=45 }),
    tipping = V({ [5]=85, [15]=85 }),
    gold = V({ [5]=85, [13]=45 }),
    cheap = V({ [5]=75, [13]=55, [14]=55 }),
    fast = V({ [5]=45, [6]=35, [14]=35 }),
    geared = V({ [3]=35, [4]=35, [5]=40, [20]=55 }),

    -- Summons & Portals (shared semantic neighborhood for reworded taxi/summon spam!)
    summon = V({ [6]=100, [19]=45, [5]=30 }),
    summons = V({ [6]=100, [19]=45, [5]=30 }),
    summ = V({ [6]=100, [19]=40 }),
    summs = V({ [6]=100, [19]=40 }),
    summoning = V({ [6]=100, [14]=60, [19]=45 }),
    taxi = V({ [6]=100, [19]=55, [5]=35, [14]=45 }),
    clicker = V({ [6]=95, [14]=50 }),
    clickers = V({ [6]=95, [14]=50 }),
    warlock = V({ [6]=75, [19]=25 }),
    lock = V({ [6]=55 }),
    portal = V({ [7]=100, [19]=55, [5]=25 }),
    portals = V({ [7]=100, [19]=55, [5]=25 }),
    port = V({ [7]=95, [19]=55 }),
    ports = V({ [7]=95, [19]=55 }),
    teleport = V({ [7]=90, [6]=50, [19]=55 }),
    water = V({ [7]=90, [14]=40 }),
    food = V({ [7]=80, [14]=35 }),
    mage = V({ [7]=75, [19]=25 }),
    -- Destinations / Cities
    bb = V({ [19]=90, [6]=60 }),
    booty = V({ [19]=90, [6]=60 }),
    bay = V({ [19]=70, [6]=45 }),
    felwood = V({ [19]=90, [6]=55, [12]=35 }),
    winterspring = V({ [19]=90, [6]=55 }),
    ws = V({ [19]=75, [6]=45 }),
    tanaris = V({ [19]=90, [6]=45 }),
    gadgetzan = V({ [19]=90, [6]=45 }),
    silithus = V({ [19]=90, [6]=50 }),
    sw = V({ [19]=85, [7]=45, [6]=35 }),
    stormwind = V({ [19]=90, [7]=50, [6]=35 }),
    ["if"] = V({ [19]=80, [7]=45 }),
    ironforge = V({ [19]=90, [7]=50 }),
    darnassus = V({ [19]=90, [7]=55 }),
    darn = V({ [19]=85, [7]=50 }),
    org = V({ [19]=85, [7]=45, [6]=35 }),
    orgrimmar = V({ [19]=90, [7]=50, [6]=35 }),
    uc = V({ [19]=85, [7]=50 }),
    undercity = V({ [19]=90, [7]=50 }),
    tb = V({ [19]=85, [7]=50 }),
    thunder = V({ [19]=75, [7]=40 }),
    bluff = V({ [19]=75, [7]=40 }),

    -- Enchanting
    enchant = V({ [8]=100, [20]=55 }),
    enchants = V({ [8]=100, [20]=55 }),
    enchanting = V({ [8]=100, [20]=50, [14]=45 }),
    enchanter = V({ [8]=100, [14]=40, [15]=35 }),
    ench = V({ [8]=100, [20]=50 }),
    encha = V({ [8]=95, [20]=45 }),
    enchnter = V({ [8]=95 }),
    crusader = V({ [8]=100, [20]=75 }),
    crus = V({ [8]=95, [20]=70 }),
    fiery = V({ [8]=95, [20]=70 }),
    lifestealing = V({ [8]=95, [20]=70 }),
    spellpower = V({ [8]=95, [20]=75 }),
    glow = V({ [8]=95, [20]=65 }),
    weapon = V({ [8]=55, [20]=75, [13]=30 }),
    bracer = V({ [8]=70, [20]=65 }),
    agi = V({ [8]=75, [20]=70 }),
    str = V({ [8]=70, [20]=70 }),
    stats = V({ [8]=75, [20]=70 }),
    speed = V({ [8]=60, [20]=55 }),

    -- Lockboxes
    lockbox = V({ [9]=100, [5]=25 }),
    lockboxes = V({ [9]=100, [5]=25 }),
    junkbox = V({ [9]=100, [5]=25 }),
    junkboxes = V({ [9]=100, [5]=25 }),
    lockpick = V({ [9]=100, [14]=45 }),
    lockpicking = V({ [9]=100, [14]=50 }),
    lockpicker = V({ [9]=100, [14]=45 }),
    picklock = V({ [9]=100, [14]=45 }),
    picking = V({ [9]=85, [14]=45 }),
    open = V({ [9]=70 }),
    opening = V({ [9]=80, [14]=45 }),
    locked = V({ [9]=90 }),
    chest = V({ [9]=65, [8]=35, [20]=35 }),
    box = V({ [9]=80 }),
    boxes = V({ [9]=90 }),
    strongbox = V({ [9]=95 }),
    footlocker = V({ [9]=90 }),
    lp = V({ [9]=85 }),
    rogue = V({ [9]=70 }),

    -- Crafting & Professions
    craft = V({ [10]=95, [20]=50, [14]=40 }),
    crafting = V({ [10]=100, [20]=55, [14]=50 }),
    crafter = V({ [10]=95, [20]=50 }),
    blacksmith = V({ [10]=100, [20]=60 }),
    blacksmithing = V({ [10]=100, [20]=60 }),
    bs = V({ [10]=85, [20]=45 }),
    leatherworker = V({ [10]=100, [20]=60 }),
    leatherworking = V({ [10]=100, [20]=60 }),
    lw = V({ [10]=85, [20]=45 }),
    tailor = V({ [10]=100, [20]=60 }),
    tailoring = V({ [10]=100, [20]=60 }),
    alchemist = V({ [10]=100, [20]=60 }),
    alchemy = V({ [10]=100, [20]=60 }),
    alch = V({ [10]=90, [20]=55 }),
    transmute = V({ [10]=95, [20]=65, [14]=45 }),
    xmute = V({ [10]=95, [20]=65, [14]=45 }),
    engineer = V({ [10]=95, [20]=60 }),
    engineering = V({ [10]=95, [20]=60 }),
    engi = V({ [10]=90, [20]=55 }),
    mats = V({ [10]=75, [8]=65, [20]=70 }),
    lionheart = V({ [10]=95, [20]=80 }),
    arcanite = V({ [10]=85, [13]=55, [20]=75 }),
    flask = V({ [10]=75, [13]=65, [20]=75 }),

    -- Guild Recruitment
    guild = V({ [11]=100 }),
    recruiting = V({ [11]=100, [18]=35 }),
    recruit = V({ [11]=95 }),
    recruitment = V({ [11]=100 }),
    roster = V({ [11]=95, [1]=35, [18]=40 }),
    members = V({ [11]=90, [23]=40 }),
    raiders = V({ [11]=90, [1]=40, [24]=35 }),
    core = V({ [11]=80, [1]=40, [24]=30 }),
    discord = V({ [11]=80, [23]=35 }),
    apply = V({ [11]=85 }),
    casual = V({ [11]=75, [23]=100 }),
    social = V({ [11]=75, [23]=100 }),
    leveling = V({ [11]=65, [23]=95, [2]=25 }),
    friendly = V({ [11]=70, [23]=90 }),
    semihc = V({ [11]=85, [24]=70, [1]=35 }),
    hardcore = V({ [11]=80, [24]=100, [1]=35 }),
    pvp = V({ [11]=45, [24]=95 }),
    tues = V({ [18]=95, [11]=55 }),
    thurs = V({ [18]=95, [11]=55 }),
    wed = V({ [18]=95, [11]=55 }),
    sun = V({ [18]=95, [11]=55 }),
    est = V({ [18]=90, [11]=45 }),
    pst = V({ [18]=45, [11]=30 }),
    server = V({ [18]=65, [11]=35 }),

    -- World Buffs & Layers
    layer = V({ [12]=100 }),
    layers = V({ [12]=100 }),
    wbuff = V({ [12]=100 }),
    wbuffs = V({ [12]=100 }),
    buff = V({ [12]=90 }),
    buffs = V({ [12]=90 }),
    head = V({ [12]=85, [1]=20 }),
    rend = V({ [12]=85 }),
    wcb = V({ [12]=100 }),
    dropping = V({ [12]=95 }),
    drop = V({ [12]=75 }),
    songflower = V({ [12]=95, [19]=45 }),
    dmf = V({ [12]=95 }),
    darkmoon = V({ [12]=95 }),
    popping = V({ [12]=90 }),

    -- Trade & Intent
    wts = V({ [13]=70, [14]=100, [5]=40 }),
    wtb = V({ [13]=70, [15]=100, [5]=40 }),
    wtt = V({ [13]=85, [14]=50, [15]=50 }),
    lfw = V({ [14]=100, [10]=45, [8]=45, [9]=40, [5]=45 }),
    selling = V({ [13]=65, [14]=95, [5]=45 }),
    buying = V({ [13]=65, [15]=95, [5]=45 }),
    lf = V({ [15]=90, [16]=45 }),
    need = V({ [15]=75, [16]=65 }),
    cod = V({ [13]=90, [5]=40 }),
    ah = V({ [13]=90 }),
    boe = V({ [13]=95, [20]=70 }),
    boes = V({ [13]=95, [20]=70 }),
    stack = V({ [13]=90, [20]=50 }),
    stacks = V({ [13]=90, [20]=50 }),
    bulk = V({ [13]=85 }),
    recipe = V({ [13]=85, [10]=50, [20]=60 }),
    pattern = V({ [13]=85, [10]=50, [20]=60 }),
    plans = V({ [13]=85, [10]=50, [20]=60 }),
    formula = V({ [13]=85, [8]=55, [20]=60 }),
    lotus = V({ [13]=90, [20]=70 }),
    herb = V({ [13]=85, [20]=60 }),
    herbs = V({ [13]=85, [20]=60 }),
    ore = V({ [13]=85, [20]=60 }),

    -- Live WoW Forever custom terms & slang
    spellblasting = V({ [8]=100, [20]=75 }),
    dragonscale = V({ [10]=95, [20]=70 }),
    epl = V({ [19]=90, [6]=60 }),
    wpl = V({ [19]=90, [6]=60 }),
    wpvp = V({ [11]=65, [24]=95 }),
    battlegrounds = V({ [11]=60, [24]=90 }),
    oce = V({ [11]=75, [18]=60 }),
    seeking = V({ [11]=80, [15]=45 }),
    relaxed = V({ [11]=70, [23]=95 }),
    veteran = V({ [11]=75, [23]=45, [24]=45 }),
}
