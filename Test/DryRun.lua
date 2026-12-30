local _, QB = ...

local DryRun = {}
QB.DryRun = DryRun

---------------------------------------------------------------------------
-- Built-in In-Game Simulator (/qb test)
---------------------------------------------------------------------------

DryRun.FIXTURES = {
    -- Forever Raids
    { sender = "Tharok",      class = "WARRIOR", ch = "LookingForGroup", msg = "LFM The Barrow Deeps 2SR MS>OS — need 1 Tank, 2 Heals, pumpers. Fresh run!" },
    { sender = "Tharok",      class = "WARRIOR", ch = "LookingForGroup", msg = "LFM The Barrow Deeps 2SR MS>OS — need 1 Tank, 2 Heals, pumpers. Fresh run!" }, -- exact repeat -> hide
    { sender = "Tharok",      class = "WARRIOR", ch = "LookingForGroup", msg = "LF1M Healer last spot for Barrow Deeps 2SR, pulling now!" }, -- meaningful delta bypass -> show!
    { sender = "Vaelin",      class = "PRIEST",  ch = "Trade",           msg = "LFM Onyxia's Lair — head HR, rest MS>OS, need 2 heals and ranged DPS" },
    { sender = "Kaelen",      class = "DRUID",   ch = "World",           msg = "LFM Hyjal Summit fresh 2SR — need Tank & Resto Shaman, attuned only" },
    -- Forever & Classic Dungeons
    { sender = "Bram",        class = "PALADIN", ch = "LookingForGroup", msg = "LFM Hall of Thanes full quest run, need Tank and 2 DPS" },
    { sender = "Drek",        class = "WARRIOR", ch = "LookingForGroup", msg = "LF1M Heal for Strat Live, orbs RR, ready at entrance" },
    { sender = "Sera",        class = "MAGE",    ch = "LookingForGroup", msg = "LFM Shaper's Terrace & Blackmaw Hold, need Tank + Heal" },
    -- PvP & Battlegrounds (Classic + WoW Forever Darkspear Islands)
    { sender = "Bloodfang",   class = "DRUID",   ch = "LookingForGroup", msg = "LFM WSG premade! Need 1 FC and 2 Heals, Discord req, PST!" },
    { sender = "Tidebreaker", class = "SHAMAN",  ch = "World",           msg = "LFM Darkspear Islands premade 12/15 — need 2 Heals + geared DPS, whisper inv" },
    { sender = "Marshal",     class = "PALADIN", ch = "LookingForGroup", msg = "LF2M AB premade queuing now, need Priest healer and ranged DPS" },
    { sender = "Marshal",     class = "PALADIN", ch = "LookingForGroup", msg = "LF2M AB premade queuing now, need Priest healer and ranged DPS" }, -- exact repeat -> hide
    -- Tank & Healer Paid Services (must separate cleanly from normal LFM!)
    { sender = "Ironwall",    class = "WARRIOR", ch = "Trade",           msg = "Geared Prot Tank for hire! Selling fast Strat/Scholo/BRD tank runs — 15g/run or 1st orb HR" },
    { sender = "Lumina",      class = "PRIEST",  ch = "Trade",           msg = "Healer LFW! Healing any 60 dungeon for 5g entrance fee + unneeded greed loot" },
    { sender = "Grimjaw",     class = "HUNTER",  ch = "Trade",           msg = "WTB Tank for BRD emp run, paying 15g + all unneeded greens" },
    -- Summons & Portals (including completely reworded spam for semantic dedupe test!)
    { sender = "Nethervex",   class = "WARLOCK", ch = "Trade",           msg = "{star} WTS Summons to Booty Bay, Dire Maul & Felwood — 5g fast clickers! {star}" },
    { sender = "Nethervex",   class = "WARLOCK", ch = "Trade",           msg = "Cheap warlock taxi to BB / Felwood / DM — 5 gold, ready now!" }, -- reworded repeat -> semantic dedupe!
    { sender = "Frostweave",  class = "MAGE",    ch = "Trade",           msg = "WTS Mage Portals to Stormwind / Ironforge / Darnassus + free water, tips appreciated!" },
    { sender = "Chillbrew",   class = "MAGE",    ch = "Trade",           msg = "WTS Lvl 55 Conjured Water & Food @ Ironforge AH — 6 stacks 1g, tips welcome!" },
    { sender = "Thirstybro",  class = "PRIEST",  ch = "Trade",           msg = "LF Mage in Stormwind for 6 stacks crystal water, tipping!" },
    { sender = "Blizzrunner", class = "MAGE",    ch = "Trade",           msg = "WTS SM Armory & Cath 1-pull Mage Boost — 10g/run, FFA loot, fast clears!" },
    -- Multi-alt syndicate spam test
    { sender = "TaxiBotOne",  class = "WARLOCK", ch = "Trade",           msg = "WTS Express Summons to Winterspring, Silithus, Booty Bay and Felwood only 5g whisper inv" },
    { sender = "TaxiBotTwo",  class = "WARLOCK", ch = "Trade",           msg = "WTS Express Summons to Winterspring, Silithus, Booty Bay and Felwood only 5g whisper inv" }, -- cross-alt repeat!
    -- Enchanting & Lockboxes & Crafting
    { sender = "Arcanist",    class = "MAGE",    ch = "Trade",           msg = "Enchanter 300/300 LFW! Crusader, Fiery, +15 Agi, Spellpower, Healing Power — your mats + tip" },
    { sender = "Shadowhand",  class = "ROGUE",   ch = "Trade",           msg = "Rogue 300/300 opening lockboxes and junkboxes in Stormwind AH, tips welcome!" },
    { sender = "Anvilborn",   class = "WARRIOR", ch = "Trade",           msg = "Master Blacksmith LFW — crafting Lionheart Helm & Titanic Leggings, your mats + 15g fee" },
    -- Guild Recruitment
    { sender = "Valerius",    class = "PALADIN", ch = "General",         msg = "<Dawnbreak Vanguard> Semi-HC guild recruiting Healers & DPS for Hyjal Summit & Barrow Deeps! Tue/Thu 8pm ST, Discord required." },
    { sender = "Valerius",    class = "PALADIN", ch = "Trade",           msg = "<Dawnbreak Vanguard> Semi-HC guild recruiting Healers & DPS for Hyjal Summit & Barrow Deeps! Tue/Thu 8pm ST, Discord required." }, -- repeat -> hide
    -- World Buffs & Layers (default ALWAYS_SHOW)
    { sender = "Buffcaller",  class = "PRIEST",  ch = "World",           msg = "Onyxia head dropping in Stormwind in 3 mins! Layer 2!" },
    -- Trade WTS
    { sender = "Goblinbank",  class = "ROGUE",   ch = "Trade",           msg = "WTS 4x Black Lotus and 10x Arcane Crystal, cheaper than AH, PST!" },
    -- Real Live WoW Forever Trade Chat Fixtures (Spaced names, B>/S>, custom enchants, <SUMMON> brackets)
    { sender = "Carrot Pipwhistle",     class = "MAGE",    ch = "Trade - English 6", msg = "[Enchanting] LFW @ SW!" },
    { sender = "Platz One",             class = "MAGE",    ch = "Trade - English 6", msg = "Free, tips welcome! WTS IF 2 [Portal: Stormwind] + lvl 45 water & food. /w me 'inv' :)" },
    { sender = "Bob Andy",              class = "WARRIOR", ch = "Trade - English 6", msg = "<Iron Oath> is a growing guild seeking casual and veteran players alike for WPVP, Battlegrounds, Dungeons and community. AUS/OCE-based - We have a relaxed vibe and are looking for the right people. All levels welcome! /w for more info" },
    { sender = "Reckless Rage",         class = "WARRIOR", ch = "Trade - English 6", msg = "LF Rogue Ironforge [Thorium Lockbox]" },
    { sender = "Icy Cake",              class = "HUNTER",  ch = "Trade - English 6", msg = "300 Dragonscale [Leatherworking] LFW [Leatherworking: Dawn Armor][Leatherworking: Timbermaw Tunic] and More! Tips Appreciated" },
    { sender = "Actualgeekin Sortashi", class = "WARRIOR", ch = "Trade - English 6", msg = "wtb summon epl" },
    { sender = "Mrs Deeli",             class = "WARLOCK", ch = "Trade - English 6", msg = "[PVP] {star}<SUMMON TANARIS{star}2G>{star} > inv < for auto > invite >" },
    { sender = "Koality Healing",       class = "PRIEST",  ch = "Trade - English 6", msg = "[Enchanting] LFW CRUSADER | +4 CHEST | FIERY | Speed | 2H Spellblasting | 2H Agi | Insight | Rev | All Neck Enchants" },
    { sender = "Crazze Light",          class = "PALADIN", ch = "Trade - English 6", msg = "B> Sageblade 400g" },
    { sender = "Kanye Jr",              class = "ROGUE",   ch = "Trade - English 6", msg = "300 Lockpicking Opening All Boxes Free Stormwind" },
    { sender = "Nice Cope",             class = "PALADIN", ch = "General - Stormwind City", msg = "LFM BARROW DEEPS need tanks + heals" },
    { sender = "Tank Tallman",          class = "WARRIOR", ch = "Trade - English 6", msg = "wtb port to IF from Darn" },
    -- Short casual reply (must NOT be hidden or spammed as ad)
    { sender = "CasualBob",   class = "HUNTER",  ch = "General",         msg = "thanks!" },
}

function DryRun.Run()
    local now = QB.SafeAPI.Now()
    local shown, hidden, multiTabOk = 0, 0, true
    local baseLineId = 900000 + math.floor(now * 10) % 50000

    for i = 1, #DryRun.FIXTURES do
        local fx = DryRun.FIXTURES[i]
        local lid = baseLineId + i
        local hide1 = QB.ChatHook.ProcessPublicMessage(
            "CHAT_MSG_CHANNEL", fx.msg, fx.sender, fx.ch, lid, nil, fx.class, now + i * 0.5
        )
        -- Simulate second ChatFrame tab receiving identical lineID
        local hide2 = QB.ChatHook.ProcessPublicMessage(
            "CHAT_MSG_CHANNEL", fx.msg, fx.sender, fx.ch, lid, nil, fx.class, now + i * 0.5
        )
        if hide1 ~= hide2 then
            multiTabOk = false
        end
        if hide1 then hidden = hidden + 1 else shown = shown + 1 end
    end

    QB.SafeAPI.Print(string.format(
        "Simulated %d Forever messages: |cFF55EE88%d shown|r, |cFFFFAA44%d hidden|r, multi-tab lineID cache: %s.",
        #DryRun.FIXTURES, shown, hidden, multiTabOk and "|cFF55EE88OK|r" or "|cFFFF5555FAIL|r"
    ))
    QB.Window.Show()
end

---------------------------------------------------------------------------
-- Addon Bootstrap, Events, Ticker & Slash Commands (/qb)
---------------------------------------------------------------------------

local boot = CreateFrame("Frame")
boot:RegisterEvent("ADDON_LOADED")
boot:RegisterEvent("PLAYER_LOGIN")
boot:RegisterEvent("GROUP_ROSTER_UPDATE")
boot:RegisterEvent("GUILD_ROSTER_UPDATE")
boot:RegisterEvent("FRIENDLIST_UPDATE")
boot:RegisterEvent("WHO_LIST_UPDATE")
boot:RegisterEvent("UPDATE_INSTANCE_INFO")
boot:RegisterEvent("PLAYER_ENTERING_WORLD")
boot:RegisterEvent("CHAT_MSG_WHISPER_INFORM")

local pruneTicker = nil

boot:SetScript("OnEvent", function(_, event, arg1, arg2)
    if event == "ADDON_LOADED" and arg1 == QB.ADDON_NAME then
        QB.SafeAPI.InitDB()
        QB.ChatHook.Install()
    elseif event == "PLAYER_LOGIN" then
        QB.SafeAPI.RefreshAllRosters()
        QB.SafeAPI.RefreshSavedInstances()
        QB.Window.Build()
        QB.Settings.Init()
        QB.Alerts.InitMinimapButton()

        if C_Timer and C_Timer.NewTicker and not pruneTicker then
            pruneTicker = C_Timer.NewTicker(30, function()
                QB.Store.Prune()
            end)
        end

        QB.SafeAPI.Print("Loaded v" .. QB.VERSION .. " — type |cFF66D9EF/qb|r to open listings, |cFF66D9EF/qb test|r to simulate.")
    elseif event == "GROUP_ROSTER_UPDATE" then
        QB.SafeAPI.RefreshGroupCache()
    elseif event == "GUILD_ROSTER_UPDATE" then
        QB.SafeAPI.RefreshGuildCache()
    elseif event == "FRIENDLIST_UPDATE" then
        QB.SafeAPI.RefreshFriendCache()
    elseif event == "WHO_LIST_UPDATE" then
        if QB.SafeAPI.RefreshWhoCache() > 0 then
            QB.Store.Notify()
        end
    elseif event == "UPDATE_INSTANCE_INFO" or event == "PLAYER_ENTERING_WORLD" then
        QB.SafeAPI.RefreshSavedInstances()
    elseif event == "CHAT_MSG_WHISPER_INFORM" then
        -- arg2 is recipient name; mark as whispered in session memory
        local target = QB.SafeAPI.PlainStr(arg2)
        if target then
            QB.Store.MarkWhispered(target)
        end
    end
end)

SLASH_QUIETBOARD1 = "/qb"
SLASH_QUIETBOARD2 = "/quietboard"
SlashCmdList["QUIETBOARD"] = function(msg)
    local cmd = string.lower((msg or ""):match("^%s*(%S*)") or "")
    if cmd == "" or cmd == "show" or cmd == "toggle" then
        QB.Window.Toggle()
    elseif cmd == "config" or cmd == "settings" or cmd == "opt" then
        QB.Settings.Open()
    elseif cmd == "test" or cmd == "sim" then
        DryRun.Run()
    elseif cmd == "quiet" then
        QB.Window.SetAllAdPolicies("DEDUPE")
        QB.SafeAPI.Print("Chat Filters set to |cFFFFD100Quiet|r (show first post, hide repeats).")
    elseif cmd == "silence" then
        QB.Window.SetAllAdPolicies("BOARD_ONLY")
        QB.SafeAPI.Print("Chat Filters set to |cFFFFD100Silence|r for Trade, Summons, Mage, Professions, and Guilds (Other stays Quiet).")
    elseif cmd == "pause" then
        if QB.db then
            QB.db.paused = not QB.db.paused
            QB.SafeAPI.Print("Chat suppression " .. (QB.db.paused and "|cFFFF8844PAUSED|r" or "|cFF55EE88RESUMED|r"))
            if QB.Window.Refresh then QB.Window.Refresh() end
        end
    elseif cmd == "status" or cmd == "stats" then
        local counts = {}
        for _, grp in ipairs(QB.Data.FILTER_GROUPS) do counts[grp.id] = 0 end
        for i = 1, #QB.Store.entryList do
            local g = QB.Data.ResolveBoardGroup(QB.Store.entryList[i].result)
            counts[g] = (counts[g] or 0) + 1
        end
        local tabParts = {}
        local polParts = {}
        local pol = (QB.db and QB.db.policies) or QB.DEFAULTS.policies
        local shortPol = { ALWAYS_SHOW = "Show", DEDUPE = "Quiet", BOARD_ONLY = "Silence" }
        for _, grp in ipairs(QB.Data.FILTER_GROUPS) do
            table.insert(tabParts, grp.short .. ": " .. tostring(counts[grp.id] or 0))
            table.insert(polParts, grp.short .. "=" .. (shortPol[pol[grp.id] or "DEDUPE"] or "Quiet"))
        end
        local mutedN = 0
        if QB.db and QB.db.muted then for _ in pairs(QB.db.muted) do mutedN = mutedN + 1 end end
        for _ in pairs(QB.Store.mutedSession or {}) do mutedN = mutedN + 1 end
        local total = QB.Store.totalProcessed or 0
        local hidden = QB.Store.blockedCount or 0
        local shown = math.max(0, total - hidden)
        QB.SafeAPI.Print(string.format("Session: %d processed (%d shown, %d hidden)%s | Muted: %d",
            total, shown, hidden, (QB.db and QB.db.paused) and " [PAUSED]" or "", mutedN))
        QB.SafeAPI.Print("Board (" .. tostring(#QB.Store.entryList) .. "): " .. table.concat(tabParts, ", "))
        QB.SafeAPI.Print("Policies: " .. table.concat(polParts, ", "))
    elseif cmd == "clear" then
        QB.Store.ClearAll()
        QB.Deduper.Reset()
        QB.SafeAPI.Print("Cleared listings and dedupe history.")
    else
        QB.SafeAPI.Print("Commands: |cFF66D9EF/qb|r (window), |cFF66D9EF/qb status|r, |cFF66D9EF/qb quiet|r, |cFF66D9EF/qb silence|r, |cFF66D9EF/qb config|r, |cFF66D9EF/qb test|r, |cFF66D9EF/qb pause|r, |cFF66D9EF/qb clear|r")
    end
end
