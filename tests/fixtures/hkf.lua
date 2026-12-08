-- Saved variables of Honorable Kills Forever 2.1.0 (HonorableKillsForeverDB),
-- in the format of its code. Every character is invented.
return {
    positions = {
        HonorableKillsForeverScreen = { x = 420, y = -180 },
    },
    characters = {
        ["Testchar Brightwood"] = {
            name = "Testchar", surname = "Brightwood", realm = "", class = "WARRIOR", kills = 1150,
            days = { ["2026-12-07"] = 25, ["2026-12-05"] = 40, ["2026-11-28"] = 12 },
        },
        ["Ardan Stonebrook"] = {
            name = "Ardan", surname = "Stonebrook", realm = "", class = "MAGE", kills = 3400,
            days = { ["2026-12-06"] = 90, ["2026-12-01"] = 15 },
        },
        -- A bank character, ignored in HKF.
        ["Brisa Vale"] = {
            name = "Brisa", surname = "Vale", realm = "", class = "PRIEST", kills = 7, ignored = true,
        },
        -- Keys left by older versions: with the realm WoW Forever returned
        -- before its hotfix of 20 November 2026, and without the surname.
        ["Corvin-CAMWOW EU5 Realm 8 PvP"] = {
            name = "Corvin", realm = "CAMWOW EU5 Realm 8 PvP", class = "ROGUE", kills = 800,
            days = { ["2026-11-15"] = 30, ["2026-11-18"] = 5 },
        },
        ["Corvin"] = {
            name = "Corvin", realm = "", class = "ROGUE", kills = 850,
            days = { ["2026-11-18"] = 9, ["2026-11-25"] = 20 },
        },
        -- Two characters with the same first name.
        ["Elan Mossgrove"] = { name = "Elan", surname = "Mossgrove", realm = "", class = "DRUID", kills = 300 },
        ["Elan Ridgewell"] = { name = "Elan", surname = "Ridgewell", realm = "", class = "HUNTER", kills = 120 },
    },
    pvp = { shown = true, rows = { lifetime = true, today = true, yesterday = true, account = true } },
    screen = { shown = false, rows = { lifetime = true, today = true } },
}
