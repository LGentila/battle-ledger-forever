-- luacheck configuration: luacheck .
std = "lua51"
max_line_length = 120
codes = true
exclude_files = { "reference/", "dist/", ".git/" }

-- Globals the add-on writes: its saved variables, key binding texts, slash
-- commands and the functions of the game's add-on menu.
globals = {
    "BattleLedgerForeverDB",
    "BINDING_HEADER_BATTLELEDGERFOREVER",
    "BINDING_NAME_BATTLELEDGERFOREVER_TOGGLE",
    "SLASH_BATTLELEDGERFOREVER1",
    "SLASH_BATTLELEDGERFOREVER2",
    "BattleLedgerForever_OnAddonCompartmentClick",
    "BattleLedgerForever_OnAddonCompartmentEnter",
    "BattleLedgerForever_OnAddonCompartmentLeave",
    "SlashCmdList",
    "UISpecialFrames",
}

-- Game functions and objects the add-on reads.
read_globals = {
    "BackdropTemplateMixin", "BreakUpLargeNumbers", "C_AddOns", "C_BattleNet", "C_Calendar", "C_ChatInfo",
    "C_DateAndTime", "C_MajorFactions", "C_PvP", "C_Texture", "C_Timer", "C_XMLUtil", "ChatFontNormal", "CreateFrame",
    "DEFAULT_CHAT_FRAME", "FlashClientIcon", "MenuUtil",
    "GameFontDisable", "GameFontDisableSmall", "GameFontHighlight", "GameFontHighlightLarge",
    "GameFontHighlightSmall", "GameFontNormal", "GameFontNormalLarge", "GameFontNormalSmall",
    "GameTooltip", "GetAddOnMetadata", "GetBattlefieldArenaFaction", "GetBattlefieldEstimatedWaitTime",
    "GetBattlefieldPortExpiration", "GetBattlefieldStatus", "GetBattlefieldTimeWaited", "GetBuildInfo",
    "GetCurrentArenaSeason", "GetCursorPosition", "GetInstanceInfo", "GetLocale", "GetMaxBattlefieldID",
    "GetNumBattlegroundTypes", "GetNumGroupMembers", "GetPVPLastWeekStats", "GetPVPLifetimeStats",
    "GetPVPSessionStats", "GetPVPThisWeekStats", "GetPVPYesterdayStats", "GetQuestResetTime",
    "GetRealmName", "GetServerTime", "GetStatistic", "GetTime", "InCombatLockdown", "IsShiftKeyDown",
    "Minimap", "PlaySound", "PlaySoundFile", "RAID_CLASS_COLORS", "SOUNDKIT", "Settings",
    "UIParent", "UnitClass", "UnitFactionGroup", "UnitGUID", "UnitLevel", "UnitName", "UNKNOWNOBJECT",
    "canaccessvalue", "date", "debugprofilestop", "geterrorhandler", "hooksecurefunc", "issecretvalue",
    "time", "wipe", "_G", "HonorableKillsForeverDB", "RankPointsForeverDB", "UIErrorsFrame",
}

-- Texts are long lines on purpose: one text, two languages, side by side.
files["Locales.lua"] = { max_line_length = false }

files["tests/"] = {
    std = "lua51",
    globals = { "arg" },
    read_globals = { "io", "os", "debug", "newproxy" },
    max_line_length = 160,
}
files["tests/mock/"] = { ignore = { "212" } }
files["tools/"] = { std = "lua51" }
