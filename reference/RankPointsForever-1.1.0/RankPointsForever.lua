-- Rank Points Forever
-- Shows, next to the PvP tab of the character window, how many rank points
-- each battleground gives for a win and for a loss, how many matches you
-- need for the next rank, and which battleground gets you there fastest.
-- The Call to Arms battleground of the week is taken into account.
--
-- Blizzard doesn't publish these values and the end-of-match screen doesn't
-- show them, so the add-on records every battleground: rank points before
-- and after, result, Call to Arms, weekly cap and a few match details. The
-- panel shows the measured values instead of the community estimates, and
-- /rpf export copies the whole record as text.
--
-- Texts follow the client language: French on frFR clients, English
-- everywhere else.

local ADDON_NAME = ...

---------------------------------------------------------------------------
-- Localization
---------------------------------------------------------------------------
local L = {
    TITLE            = "Rank Points",
    -- Panel
    RANK_IN          = "Rank %d: %s pts",
    MAX_SHORT        = "Maximum rank",
    COL_WIN          = "Win",
    COL_LOSS         = "Loss",
    COL_NEED         = "Rank up",
    NEED_BOTH        = "%dW / %dL",
    NEED_WINS        = "%dW",
    NEED_ANY         = "1 match",
    NEED_NONE        = "-",
    CAP_FOOTER       = "Weekly cap: %s pts left",
    CAP_FOOTER_DONE  = "Weekly cap reached, reset in %s",
    CTA_UNKNOWN      = "Call to Arms unknown: /rpf cta",
    NO_RANK_DATA     = "Rank data not available yet.",
    NO_BATTLEGROUND  = "No battleground found yet.",
    -- Tooltip
    TT_SEASON_WEEK   = "Season %d, week %d",
    TT_PROGRESS      = "Progress to rank %d",
    TT_SEASON        = "Season total",
    TT_WEEKLY_CAP    = "Weekly cap",
    TT_CAP_LEFT      = "%s points left",
    TT_CAP_REACHED   = "reached",
    TT_RESET         = "Weekly reset in",
    TT_NONE          = "unknown",
    TT_MINUTES       = "%d min",
    TT_MEASURED      = "measured %d times",
    TT_MEASURED_ONE  = "measured once",
    TT_NOT_MEASURED  = "not measured yet",
    TT_COLORS        = "White: measured by the add-on. Grey: community estimate.",
    TT_LEGEND        = "W / L: wins or losses needed for the next rank. Green: best pick.",
    TT_DATA          = "%d battlegrounds recorded. /rpf export to copy them.",
    HINT_MOVE        = "Shift + drag to move",
    CTA              = "Call to Arms",
    SOURCE_GAME      = "Detected by the game.",
    SOURCE_CALENDAR  = "Found in the calendar.",
    SOURCE_MANUAL    = "Set by you until the weekly reset.",
    -- Chat
    THOUSANDS        = ",",
    COLON            = ": ",
    RESULT_WIN       = "victory",
    RESULT_LOSS      = "defeat",
    RESULT_DRAW      = "draw",
    RESULT_LEFT      = "left before the end",
    RESULT_UNKNOWN   = "result unknown",
    CTA_SHORT        = "Call to Arms",
    GAIN             = "%s (%s): %s rank points.",
    TO_GO            = "%s to go for rank %d.",
    RANK_UP          = "Rank %d reached!",
    CAPPED           = "Weekly cap reached: no more rank points until the reset.",
    MAX_REACHED      = "Maximum rank reached.",
    SUMMARY_RANK     = "%s points to go for rank %d.",
    SUMMARY_CAP      = "Weekly cap: %s points left.",
    SUMMARY_CAPPED   = "Weekly cap reached, reset in %s.",
    SUMMARY_ROW      = "%s: win %s, loss %s",
    SUMMARY_NEED     = ", rank up in %s",
    CTA_TAG          = " (Call to Arms)",
    WIN_ONE          = "%d win",
    WIN_MANY         = "%d wins",
    LOSS_ONE         = "%d loss",
    LOSS_MANY        = "%d losses",
    OR               = " or ",
    ANY_RESULT       = "1 match, win or lose",
    BEST             = "Best pick: %s.",
    CTA_NOW          = "Call to Arms: %s. %s",
    CTA_NOW_NONE     = "Call to Arms: unknown.",
    CTA_HELP         = "To set it yourself: /rpf cta <number>",
    CTA_HELP2        = "/rpf cta none: no Call to Arms this week. /rpf cta auto: automatic detection.",
    CTA_SET          = "%s is the Call to Arms battleground until the weekly reset.",
    CTA_SET_NONE     = "No Call to Arms until the weekly reset.",
    CTA_AUTO         = "Call to Arms detected automatically again.",
    CTA_ERR          = "Unknown battleground. Type /rpf cta to see the list.",
    -- Collected data
    STATS_HEADER     = "Rank points measured (%d battlegrounds recorded):",
    STATS_NONE       = "No battleground measured yet.",
    STATS_ROW        = "%s: %s (%s)",
    STATS_ROW_RANGE  = "%s: median %s (%s, from %s to %s)",
    MATCHES_ONE      = "1 match",
    MATCHES_MANY     = "%d matches",
    STATS_EXPORT     = "To copy all the data: /rpf export",
    LOG_EMPTY        = "No battleground recorded yet for this character.",
    LOG_HEADER       = "Last battlegrounds of this character:",
    LOG_CAPPED       = " (cap reached)",
    DATE_FORMAT      = "%m/%d %H:%M",
    FORGET_DONE      = "Panel values reset: estimates are shown until new matches are measured. The recorded data is kept.",
    CLEAR_ASK        = "This deletes the %d recorded battlegrounds. Copy them first with /rpf export. To confirm: /rpf clear confirm",
    CLEAR_DONE       = "Recorded data deleted.",
    EXPORT_TITLE     = "Rank Points: data export",
    EXPORT_HINT      = "The text is selected: press Ctrl+C to copy it, then paste it in a message. Escape to close.",
    EXPORT_SELECT    = "Select all",
    EXPORT_COUNT     = "%d battlegrounds, %d weeks",
    -- Window
    RESET_DONE       = "Position reset.",
    SHOWN_ON         = "Shown on: %s",
    NOT_FOUND        = "PvP window not detected yet. Open it once, or use /rpf attach <FrameName>.",
    ATTACH_OK        = "The panel will be shown on %s.",
    ATTACH_ERR       = "No frame named \"%s\". Hover the window and type /fstack to find its name.",
    ATTACH_ARG       = "Give a frame name, for example: /rpf attach PVPRankFrame",
    AUTO_DONE        = "Automatic PvP window detection re-enabled.",
    TIME_DH          = "%d d %d h",
    TIME_HM          = "%d h %d min",
    TIME_M           = "%d min",
    HELP = {
        "/rpf: rank points per battleground and best pick, in chat",
        "/rpf cta: show or set the Call to Arms battleground",
        "/rpf stats: the rank points measured so far",
        "/rpf export: copy all the recorded data as text",
        "/rpf log: last battlegrounds of this character",
        "/rpf forget: show the estimates again (the recorded data is kept)",
        "/rpf clear: delete the recorded data",
        "/rpf reset: move the panel back to its default position",
        "/rpf attach <FrameName>: show the panel on another frame",
        "/rpf auto: go back to automatic detection of the PvP window",
    },
}

if GetLocale() == "frFR" then
    local fr = {
        TITLE            = "Points de rang",
        RANK_IN          = "Rang %d : %s pts",
        MAX_SHORT        = "Rang maximum",
        COL_WIN          = "Vict.",
        COL_LOSS         = "Déf.",
        COL_NEED         = "Pour monter",
        NEED_BOTH        = "%dV / %dD",
        NEED_WINS        = "%dV",
        NEED_ANY         = "1 partie",
        CAP_FOOTER       = "Plafond hebdo : encore %s pts",
        CAP_FOOTER_DONE  = "Plafond hebdo atteint, réinitialisation dans %s",
        CTA_UNKNOWN      = "Appel aux armes inconnu : /rpf cta",
        NO_RANK_DATA     = "Données de rang pas encore disponibles.",
        NO_BATTLEGROUND  = "Aucun champ de bataille trouvé pour l'instant.",
        TT_SEASON_WEEK   = "Saison %d, semaine %d",
        TT_PROGRESS      = "Progression vers le rang %d",
        TT_SEASON        = "Total de la saison",
        TT_WEEKLY_CAP    = "Plafond hebdo",
        TT_CAP_LEFT      = "encore %s points",
        TT_CAP_REACHED   = "atteint",
        TT_RESET         = "Réinitialisation dans",
        TT_NONE          = "inconnu",
        TT_MINUTES       = "%d min",
        TT_MEASURED      = "mesuré %d fois",
        TT_MEASURED_ONE  = "mesuré une fois",
        TT_NOT_MEASURED  = "pas encore mesuré",
        TT_COLORS        = "Blanc : mesuré par l'add-on. Gris : estimation de la communauté.",
        TT_LEGEND        = "V / D : victoires ou défaites nécessaires pour le rang suivant. Vert : meilleur choix.",
        TT_DATA          = "%d champs de bataille enregistrés. /rpf export pour les copier.",
        HINT_MOVE        = "Maj + glisser pour déplacer",
        CTA              = "Appel aux armes",
        SOURCE_GAME      = "Détecté par le jeu.",
        SOURCE_CALENDAR  = "Trouvé dans le calendrier.",
        SOURCE_MANUAL    = "Défini par vous jusqu'à la réinitialisation hebdomadaire.",
        THOUSANDS        = " ",
        COLON            = " : ",
        RESULT_WIN       = "victoire",
        RESULT_LOSS      = "défaite",
        RESULT_DRAW      = "match nul",
        RESULT_LEFT      = "quitté avant la fin",
        RESULT_UNKNOWN   = "résultat inconnu",
        CTA_SHORT        = "appel aux armes",
        GAIN             = "%s (%s) : %s points de rang.",
        TO_GO            = "Encore %s pour le rang %d.",
        RANK_UP          = "Rang %d atteint !",
        CAPPED           = "Plafond hebdomadaire atteint : plus de points de rang jusqu'à la réinitialisation.",
        MAX_REACHED      = "Rang maximum atteint.",
        SUMMARY_RANK     = "Encore %s points pour le rang %d.",
        SUMMARY_CAP      = "Plafond hebdo : encore %s points.",
        SUMMARY_CAPPED   = "Plafond hebdo atteint, réinitialisation dans %s.",
        SUMMARY_ROW      = "%s : victoire %s, défaite %s",
        SUMMARY_NEED     = ", rang suivant en %s",
        CTA_TAG          = " (appel aux armes)",
        WIN_ONE          = "%d victoire",
        WIN_MANY         = "%d victoires",
        LOSS_ONE         = "%d défaite",
        LOSS_MANY        = "%d défaites",
        OR               = " ou ",
        ANY_RESULT       = "1 partie, gagnée ou perdue",
        BEST             = "Meilleur choix : %s.",
        CTA_NOW          = "Appel aux armes : %s. %s",
        CTA_NOW_NONE     = "Appel aux armes : inconnu.",
        CTA_HELP         = "Pour le définir vous-même : /rpf cta <numéro>",
        CTA_HELP2        = "/rpf cta none : pas d'appel aux armes cette semaine. /rpf cta auto : détection automatique.",
        CTA_SET          = "%s est le champ de bataille de l'appel aux armes jusqu'à la réinitialisation hebdomadaire.",
        CTA_SET_NONE     = "Pas d'appel aux armes jusqu'à la réinitialisation hebdomadaire.",
        CTA_AUTO         = "Appel aux armes de nouveau détecté automatiquement.",
        CTA_ERR          = "Champ de bataille inconnu. Tapez /rpf cta pour voir la liste.",
        STATS_HEADER     = "Points de rang mesurés (%d champs de bataille enregistrés) :",
        STATS_NONE       = "Aucun champ de bataille mesuré pour l'instant.",
        STATS_ROW        = "%s : %s (%s)",
        STATS_ROW_RANGE  = "%s : médiane %s (%s, de %s à %s)",
        MATCHES_ONE      = "1 partie",
        MATCHES_MANY     = "%d parties",
        STATS_EXPORT     = "Pour copier toutes les données : /rpf export",
        LOG_EMPTY        = "Aucun champ de bataille enregistré pour ce personnage.",
        LOG_HEADER       = "Derniers champs de bataille de ce personnage :",
        LOG_CAPPED       = " (plafond atteint)",
        DATE_FORMAT      = "%d/%m %H:%M",
        FORGET_DONE      = "Valeurs du panneau réinitialisées : les estimations sont affichées jusqu'aux prochaines mesures. Les données enregistrées sont conservées.",
        CLEAR_ASK        = "Ceci efface les %d champs de bataille enregistrés. Copiez-les d'abord avec /rpf export. Pour confirmer : /rpf clear confirm",
        CLEAR_DONE       = "Données enregistrées effacées.",
        EXPORT_TITLE     = "Points de rang : export des données",
        EXPORT_HINT      = "Le texte est sélectionné : appuyez sur Ctrl+C pour le copier, puis collez-le dans un message. Échap pour fermer.",
        EXPORT_SELECT    = "Tout sélectionner",
        EXPORT_COUNT     = "%d champs de bataille, %d semaines",
        RESET_DONE       = "Position réinitialisée.",
        SHOWN_ON         = "Affiché sur : %s",
        NOT_FOUND        = "Fenêtre JcJ pas encore détectée. Ouvrez-la une fois, ou utilisez /rpf attach <NomDuCadre>.",
        ATTACH_OK        = "Le panneau sera affiché sur %s.",
        ATTACH_ERR       = "Aucun cadre nommé « %s ». Survolez la fenêtre et tapez /fstack pour trouver son nom.",
        ATTACH_ARG       = "Indiquez un nom de cadre, par exemple : /rpf attach PVPRankFrame",
        AUTO_DONE        = "Détection automatique de la fenêtre JcJ réactivée.",
        TIME_DH          = "%d j %d h",
        TIME_HM          = "%d h %d min",
        TIME_M           = "%d min",
        HELP = {
            "/rpf : points de rang par champ de bataille et meilleur choix, dans la discussion",
            "/rpf cta : affiche ou définit le champ de bataille de l'appel aux armes",
            "/rpf stats : les points de rang mesurés jusqu'ici",
            "/rpf export : copie toutes les données enregistrées sous forme de texte",
            "/rpf log : derniers champs de bataille de ce personnage",
            "/rpf forget : réaffiche les estimations (les données enregistrées sont conservées)",
            "/rpf clear : efface les données enregistrées",
            "/rpf reset : remet le panneau à sa position par défaut",
            "/rpf attach <NomDuCadre> : affiche le panneau sur un autre cadre",
            "/rpf auto : revient à la détection automatique de la fenêtre JcJ",
        },
    }
    for key, text in pairs(fr) do
        L[key] = text
    end
end

---------------------------------------------------------------------------
-- Settings
---------------------------------------------------------------------------
-- The PvP rank is the renown of this major faction. Blizzard's own PvP tab
-- reads it the same way (Blizzard_UIPanels_Game/Camelot/PVPRankFrame.lua).
local RANK_FACTION_ID = 2800

-- Community estimates, shown until the add-on has measured a value itself.
-- Source: player reports on the Blizzard forums (Warsong Gulch, November
-- 2026). Blizzard has not published official numbers.
local ESTIMATES = {
    normal  = { win = 100, loss = 25 },
    holiday = { win = 150, loss = 35 },
}

-- The panel shows the median of the last measures: one odd value is
-- ignored, and a real change shows after two matches.
local MAX_SAMPLES       = 3
local MAX_MATCHES       = 5000      -- battlegrounds kept in the record, oldest dropped first
local SAME_MATCH_DELAY  = 60 * 60   -- a match snapshot older than this is dropped
local FINALIZE_DELAY    = 3         -- seconds after leaving before reading the points
local RETRY_DELAY       = 12        -- second read if no points had arrived yet
local SCOREBOARD_CHECKS = { 2, 8 }  -- seconds after the end of the match
local DB_VERSION        = 2

-- PvP window of WoW Forever (PvP tab of the character window), and the
-- column of tabs on the right of the character window: the panel goes to
-- the right of the tabs.
local CANDIDATES = { "PVPRankFrame" }
local TABS_FRAME = "CharacterFrameModeTabs"
local DEFAULT_X, DEFAULT_Y = 2, 0        -- from the top-right corner of the tabs
local FALLBACK_X, FALLBACK_Y = 68, -30   -- from the top-right corner of the window

local PADDING          = 8
local ICON_SIZE        = 18
local TABLE_ROW_HEIGHT = 14
local COLUMN_GAP       = 10
local MIN_WIDTH        = 200

-- Yellow star (raid target icon) marking the Call to Arms battleground.
local STAR = "|TInterface\\TargetingFrame\\UI-RaidTargetingIcon_1:0|t"

local WHITE = { 1, 1, 1 }
local SOFT  = { 0.8, 0.8, 0.8 }
local GREY  = { 0.55, 0.55, 0.55 }
local GOLD  = { 1, 0.82, 0 }
local GREEN = { 0.25, 1, 0.25 }
local RED   = { 1, 0.35, 0.35 }

local db
local characterKey
local lastTotal       -- last season total read, used if a read fails at the start of a match
local calendarHoliday -- Call to Arms found in today's calendar: { name, day }
local calendarTitles  -- titles of today's holidays, kept as raw data
local currentParent, currentParentName
local hookedFrames = {}
local pendingRefresh = false
local finalizeToken = 0

---------------------------------------------------------------------------
-- Helpers
---------------------------------------------------------------------------
local function Print(msg)
    DEFAULT_CHAT_FRAME:AddMessage("|cffffd100" .. L.TITLE .. "|r" .. L.COLON .. msg)
end

-- "Secret" values from the modern API cannot be compared or formatted
-- during combat.
local function IsSecret(value)
    return issecretvalue ~= nil and issecretvalue(value) and true or false
end

-- True when the value exists and can be read. Checked in this order because
-- a secret value cannot even be compared to nil.
local function IsUsable(value)
    return not IsSecret(value) and value ~= nil
end

local function PassResults(ok, ...)
    if ok then
        return ...
    end
    return nil
end

-- Calls fn if it exists, and returns nil instead of raising an error.
local function SafeCall(fn, ...)
    if type(fn) ~= "function" then
        return nil
    end
    return PassResults(pcall(fn, ...))
end

-- A usable number, or nil.
local function Number(value)
    if not IsUsable(value) then
        return nil
    end
    return tonumber(value)
end

-- A usable positive number, or nil.
local function PositiveNumber(value)
    value = Number(value)
    if value and value > 0 then
        return value
    end
    return nil
end

local function FormatNumber(n)
    n = Number(n)
    if not n then
        return "?"
    end
    n = math.floor(n)
    if BreakUpLargeNumbers then
        local ok, s = pcall(BreakUpLargeNumbers, n)
        if ok and type(s) == "string" then
            return s
        end
    end
    local s = tostring(n)
    local sign, digits = s:match("^(%-?)(%d+)$")
    if not digits then
        return s
    end
    digits = digits:reverse():gsub("(%d%d%d)", "%1" .. L.THOUSANDS):reverse()
    if digits:sub(1, #L.THOUSANDS) == L.THOUSANDS then
        digits = digits:sub(#L.THOUSANDS + 1)
    end
    return sign .. digits
end

local function FormatTime(seconds)
    seconds = PositiveNumber(seconds)
    if not seconds then
        return "?"
    end
    local days = math.floor(seconds / 86400)
    local hours = math.floor((seconds % 86400) / 3600)
    local minutes = math.floor((seconds % 3600) / 60)
    if days > 0 then
        return L.TIME_DH:format(days, hours)
    elseif hours > 0 then
        return L.TIME_HM:format(hours, minutes)
    end
    return L.TIME_M:format(math.max(minutes, 1))
end

local function SecondsUntilReset()
    return PositiveNumber(C_DateAndTime and SafeCall(C_DateAndTime.GetSecondsUntilWeeklyReset))
end

local function NextResetTime()
    return time() + (SecondsUntilReset() or 7 * 24 * 3600)
end

-- The next weekly reset, rounded to the hour: identifies the current week.
local function WeekKey()
    local seconds = SecondsUntilReset()
    if not seconds then
        return nil
    end
    return math.floor((time() + seconds) / 3600 + 0.5) * 3600
end

local function GetFrameByName(name)
    local f = name and _G[name]
    if type(f) == "table" and type(f.IsObjectType) == "function" and f:IsObjectType("Frame") then
        return f
    end
    return nil
end

local function SortedCopy(values)
    local sorted = {}
    for i, value in ipairs(values) do
        sorted[i] = value
    end
    table.sort(sorted)
    return sorted
end

local function Median(values)
    local sorted = SortedCopy(values)
    local n = #sorted
    if n == 0 then
        return nil
    elseif n % 2 == 1 then
        return sorted[(n + 1) / 2]
    end
    return math.floor((sorted[n / 2] + sorted[n / 2 + 1]) / 2 + 0.5)
end

-- Adds a value to a set kept as a ";"-separated string (easy to read in the
-- saved variables and in the export).
local function AddToSet(set, value)
    if type(value) ~= "string" or value == "" then
        return set
    end
    if type(set) ~= "string" or set == "" then
        return value
    end
    for item in (set .. ";"):gmatch("(.-);") do
        if item == value then
            return set
        end
    end
    return set .. ";" .. value
end

local function AddonVersion()
    local getMetadata = (C_AddOns and C_AddOns.GetAddOnMetadata) or GetAddOnMetadata
    local version = SafeCall(getMetadata, ADDON_NAME, "Version")
    return type(version) == "string" and version or "?"
end

local function GameBuild()
    local version, build = SafeCall(GetBuildInfo)
    if type(version) == "string" then
        return version .. (build and ("." .. tostring(build)) or "")
    end
    return nil
end

local function CurrentSeason()
    return PositiveNumber(SafeCall(GetCurrentArenaSeason))
end

-- Honorable kills of the day, to count the ones made during a match.
local function KillsToday()
    return Number(SafeCall(GetPVPSessionStats))
end

---------------------------------------------------------------------------
-- Saved data
---------------------------------------------------------------------------
-- RankPointsForeverDB = {
--   version    = 2,
--   matches    = { record, ... },    -- every battleground, oldest first
--   weeks      = { [nextReset] = { cap, Call to Arms, raw signals } },
--   names      = { [key] = battleground name },
--   holiday    = { name, expires },  -- Call to Arms set by hand
--   displayFrom = time,              -- /rpf forget: panel ignores older matches
--   positions  = { [frameName] = { x, y } },
--   characters = { ["Name-Realm"] = { id, pending } },
-- }
-- A battleground's key is its instance map ID (see ResolveKey). Records
-- name characters by a number only, so the export can be shared.

local function CharacterId(data)
    if not data.id then
        db.nextCharacterId = (db.nextCharacterId or 0) + 1
        data.id = db.nextCharacterId
    end
    return data.id
end

-- Version 1 kept the last measures and a short history per character:
-- the history becomes match records, so nothing measured is lost.
local function MigrateDB()
    if (db.version or 1) >= DB_VERSION then
        return
    end
    if type(db.learned) == "table" then
        for key, entry in pairs(db.learned) do
            if type(entry) == "table" and type(entry.name) == "string" then
                db.names[key] = entry.name
            end
        end
    end
    for _, data in pairs(db.characters) do
        if type(data) == "table" and type(data.history) == "table" then
            for _, h in ipairs(data.history) do
                local key
                for k, name in pairs(db.names) do
                    if name == h.name then
                        key = k
                    end
                end
                table.insert(db.matches, {
                    time = h.time, char = CharacterId(data), bg = h.name,
                    key = key or ("name:" .. tostring(h.name)), result = h.result,
                    cta = h.holiday and true or false, gain = h.gain, capped = h.capped,
                    migrated = true,
                })
            end
            data.history = nil
        end
    end
    table.sort(db.matches, function(a, b)
        return (a.time or 0) < (b.time or 0)
    end)
    db.learned = nil
    db.positions = {} -- the panel is now placed next to the tabs
    db.version = DB_VERSION
end

local function InitDB()
    if db then
        return
    end
    RankPointsForeverDB = RankPointsForeverDB or {}
    db = RankPointsForeverDB
    db.matches = db.matches or {}
    db.weeks = db.weeks or {}
    db.names = db.names or {}
    db.positions = db.positions or {}
    db.characters = db.characters or {}
    if not db.version and #db.matches == 0 and not db.learned then
        db.version = DB_VERSION -- new install
    end
    MigrateDB()
end

local function InitCharacter()
    local name = UnitName and UnitName("player")
    if not name then
        return
    end
    local realm = (GetRealmName and GetRealmName()) or ""
    characterKey = name .. "-" .. realm
end

local function CharacterData()
    if not (db and characterKey) then
        return nil
    end
    local data = db.characters[characterKey]
    if not data then
        data = {}
        db.characters[characterKey] = data
    end
    CharacterId(data)
    return data
end

---------------------------------------------------------------------------
-- Rank
---------------------------------------------------------------------------
local function TotalForRank(rank)
    if not (C_MajorFactions and rank) then
        return nil
    end
    return Number(SafeCall(C_MajorFactions.GetTotalReputationForRenownLevel, RANK_FACTION_ID, rank))
end

-- Reads the rank, the points toward the next rank, the season total and
-- this week's cap. Returns nil if the game doesn't give them yet, and
-- nil, true if they are hidden for now (combat).
local function GetRankState()
    if not C_MajorFactions then
        return nil
    end
    local info = SafeCall(C_MajorFactions.GetMajorFactionProgressionInfo, RANK_FACTION_ID)
    if IsSecret(info) then
        return nil, true
    end
    if type(info) ~= "table" then
        return nil
    end
    local rank, earned, threshold = info.renownLevel, info.renownReputationEarned, info.renownLevelThreshold
    if IsSecret(rank) or IsSecret(earned) or IsSecret(threshold) then
        return nil, true
    end
    rank, earned, threshold = tonumber(rank), tonumber(earned), tonumber(threshold)
    if not (rank and earned and threshold) then
        return nil
    end

    local s = { rank = rank, earned = earned, threshold = threshold }
    s.maxRank = PositiveNumber(info.maxLevel)
    s.week = PositiveNumber(info.weekNumber)
    s.isMax = s.maxRank ~= nil and rank >= s.maxRank
    if not s.isMax and threshold > 0 then
        s.remaining = math.max(threshold - earned, 0)
    end

    local base = TotalForRank(rank)
    if base then
        s.total = base + earned
        lastTotal = s.total
    end

    -- The weekly cap is a rank: the season total can't go past the points
    -- that rank needs until the next weekly reset.
    s.capRank = PositiveNumber(info.currentWeekProgressiveMaxLevel)
    if s.capRank then
        s.capTotal = PositiveNumber(TotalForRank(s.capRank))
        if s.capTotal and s.total then
            s.weekLeft = math.max(s.capTotal - s.total, 0)
            s.capped = s.weekLeft <= 0
        else
            s.capped = rank >= s.capRank
        end
    end
    return s
end

---------------------------------------------------------------------------
-- Battlegrounds
---------------------------------------------------------------------------
-- Key under which a battleground's records are saved: its instance map ID,
-- or its name when the ID is missing. A battleground recorded before keeps
-- the key it was saved under, found by its name.
local function ResolveKey(mapID, name)
    local hasName = IsUsable(name) and type(name) == "string" and name ~= ""
    if hasName and db then
        for key, known in pairs(db.names) do
            if known == name then
                return key
            end
        end
    end
    local id = PositiveNumber(mapID)
    if id then
        return tostring(id)
    end
    if hasName then
        return "name:" .. name
    end
    return nil
end

-- Returns the battlegrounds to show (the ones the character can enter, in
-- the game's order) and all of them. Each entry has key, name, canEnter and
-- flaggedHoliday (the game marks it as the Call to Arms battleground).
local function GetBattlegrounds()
    local all, seen = {}, {}
    local count = PositiveNumber(SafeCall(GetNumBattlegroundTypes))
    if count and C_PvP then
        for i = 1, count do
            local info = SafeCall(C_PvP.GetBattlegroundInfo, i)
            if type(info) == "table" and IsUsable(info.name) and type(info.name) == "string"
                and info.name ~= ""
                and not (IsUsable(info.isRandom) and info.isRandom)
                and not (IsUsable(info.isTrainingGround) and info.isTrainingGround) then
                local key = ResolveKey(info.mapID, info.name)
                if key and not seen[key] then
                    seen[key] = true
                    table.insert(all, {
                        key = key,
                        name = info.name,
                        canEnter = not (IsUsable(info.canEnter) and info.canEnter == false),
                        flaggedHoliday = IsUsable(info.isHoliday) and info.isHoliday == true,
                    })
                end
            end
        end
    end

    -- No list from the game yet: fall back on the battlegrounds recorded before.
    if #all == 0 and db then
        for key, name in pairs(db.names) do
            if type(name) == "string" then
                table.insert(all, { key = key, name = name, canEnter = true })
            end
        end
        table.sort(all, function(a, b)
            return a.name < b.name
        end)
    end

    local shown = {}
    for _, bg in ipairs(all) do
        if bg.canEnter then
            table.insert(shown, bg)
        end
    end
    if #shown == 0 then
        shown = all
    end
    return shown, all
end

local function GetInstance()
    if not GetInstanceInfo then
        return nil
    end
    local ok, name, instanceType, _, _, _, _, _, instanceID = pcall(GetInstanceInfo)
    if not ok then
        return nil
    end
    return name, instanceType, instanceID
end

local function InBattleground()
    local _, instanceType = GetInstance()
    if IsUsable(instanceType) and instanceType == "pvp" then
        return true
    end
    local isBattleground = C_PvP and SafeCall(C_PvP.IsBattleground)
    return IsUsable(isBattleground) and isBattleground == true
end

-- The team the player fights for in the battleground: 0 Horde, 1 Alliance.
local function MyTeamIndex()
    local index = SafeCall(GetBattlefieldArenaFaction)
    if IsUsable(index) and (index == 0 or index == 1) then
        return index
    end
    local faction = UnitFactionGroup and UnitFactionGroup("player")
    if faction == "Horde" then
        return 0
    elseif faction == "Alliance" then
        return 1
    end
    return nil
end

---------------------------------------------------------------------------
-- Call to Arms
---------------------------------------------------------------------------
local function Today()
    local now = C_DateAndTime and SafeCall(C_DateAndTime.GetCurrentCalendarTime)
    if type(now) == "table" and tonumber(now.year) and tonumber(now.month) and tonumber(now.monthDay) then
        return string.format("%04d-%02d-%02d", now.year, now.month, now.monthDay), now
    end
    return nil
end

local function Minutes(t)
    if type(t) ~= "table" then
        return 0
    end
    return (tonumber(t.hour) or 0) * 60 + (tonumber(t.minute) or 0)
end

-- Looks for the Call to Arms in today's calendar: a holiday whose title
-- contains a battleground name. Also keeps today's holiday titles.
local function ScanCalendar(all)
    calendarHoliday, calendarTitles = nil, nil
    if not (C_Calendar and C_Calendar.GetNumDayEvents and C_Calendar.GetDayEvent and C_Calendar.GetMonthInfo) then
        return
    end
    pcall(function()
        local day, now = Today()
        if not day then
            return
        end
        -- Calendar days are counted from the month the calendar shows.
        local shown = C_Calendar.GetMonthInfo(0)
        if type(shown) ~= "table" then
            return
        end
        local offset = (now.year - shown.year) * 12 + (now.month - shown.month)
        local count = C_Calendar.GetNumDayEvents(offset, now.monthDay)
        if not IsUsable(count) then
            return
        end
        local nowMinutes = Minutes(now)
        for i = 1, count do
            local event = C_Calendar.GetDayEvent(offset, now.monthDay, i)
            if type(event) == "table" and IsUsable(event.title) and IsUsable(event.calendarType)
                and event.calendarType == "HOLIDAY" then
                -- A holiday shows on its first and last days even outside its hours.
                local active = true
                if event.sequenceType == "START" then
                    active = nowMinutes >= Minutes(event.startTime)
                elseif event.sequenceType == "END" then
                    active = nowMinutes < Minutes(event.endTime)
                end
                if active then
                    calendarTitles = AddToSet(calendarTitles, event.title)
                    local title = event.title:lower()
                    for _, bg in ipairs(all) do
                        if title:find(bg.name:lower(), 1, true) then
                            calendarHoliday = { name = bg.name, day = day }
                        end
                    end
                end
            end
        end
    end)
end

-- Returns the Call to Arms battleground (an entry of the list) and how it
-- was found: "manual", "game" or "calendar".
local function GetHoliday(all)
    local override = db and db.holiday
    if override then
        if not override.expires or time() >= override.expires then
            db.holiday = nil
        elseif override.name then
            for _, bg in ipairs(all) do
                if bg.name == override.name then
                    return bg, "manual"
                end
            end
            return { key = ResolveKey(nil, override.name), name = override.name }, "manual"
        else
            return nil, "manual" -- set to none
        end
    end
    for _, bg in ipairs(all) do
        if bg.flaggedHoliday then
            return bg, "game"
        end
    end
    if calendarHoliday and calendarHoliday.day == Today() then
        for _, bg in ipairs(all) do
            if bg.name == calendarHoliday.name then
                return bg, "calendar"
            end
        end
    end
    return nil
end

local function SourceText(source)
    if source == "manual" then
        return L.SOURCE_MANUAL
    elseif source == "calendar" then
        return L.SOURCE_CALENDAR
    end
    return L.SOURCE_GAME
end

local function GameFlags(all)
    local flags
    for _, bg in ipairs(all) do
        if bg.flaggedHoliday then
            flags = AddToSet(flags, bg.name)
        end
    end
    return flags
end

-- Keeps, for each week, the weekly cap and the Call to Arms, with the raw
-- signals they were found from.
local function RecordWeek()
    local key = db and WeekKey()
    if not key then
        return
    end
    local s = GetRankState()
    local _, all = GetBattlegrounds()
    local holiday, source = GetHoliday(all)
    local week = db.weeks[key] or { firstSeen = time() }
    week.lastSeen = time()
    week.season = CurrentSeason() or week.season
    if s then
        week.seasonWeek = s.week or week.seasonWeek
        week.capRank = s.capRank or week.capRank
        week.capTotal = s.capTotal or week.capTotal
    end
    if holiday then
        week.cta = AddToSet(week.cta, holiday.name)
        week.ctaSource = AddToSet(week.ctaSource, source)
    end
    week.gameFlags = AddToSet(week.gameFlags, GameFlags(all))
    if calendarTitles then
        for title in (calendarTitles .. ";"):gmatch("(.-);") do
            week.calendar = AddToSet(week.calendar, title)
        end
    end
    db.weeks[key] = week
end

---------------------------------------------------------------------------
-- Points per battleground
---------------------------------------------------------------------------
local function SlotName(result, holiday)
    return result .. (holiday and "H" or "")
end

-- A record tells what a battleground gives for a result when the match was
-- won or lost and the cap didn't cut the points.
local function IsLearnable(match)
    return (match.result == "win" or match.result == "loss") and not match.capped
        and type(match.gain) == "number" and match.gain >= 0 and match.key ~= nil
end

-- Last measures per battleground, result and Call to Arms (since
-- /rpf forget), number of measured matches and durations per battleground.
local function BuildMeasures()
    local m = { slots = {}, counts = {}, durationSum = {}, durationCount = {} }
    if not db then
        return m
    end
    local from = db.displayFrom or 0
    for i = #db.matches, 1, -1 do
        local match = db.matches[i]
        local key = match.key
        if IsLearnable(match) and (match.time or 0) >= from then
            m.counts[key] = (m.counts[key] or 0) + 1
            local slots = m.slots[key] or {}
            m.slots[key] = slots
            local slot = SlotName(match.result, match.cta)
            local samples = slots[slot] or {}
            slots[slot] = samples
            if #samples < MAX_SAMPLES then
                table.insert(samples, match.gain)
            end
        end
        if key and type(match.duration) == "number" then
            m.durationSum[key] = (m.durationSum[key] or 0) + match.duration
            m.durationCount[key] = (m.durationCount[key] or 0) + 1
        end
    end
    return m
end

local function AverageMinutes(measures, key)
    local n = measures.durationCount[key]
    if n and n > 0 then
        return math.max(1, math.floor(measures.durationSum[key] / n / 60 + 0.5))
    end
    return nil
end

-- Points for a result ("win" or "loss") in a battleground: the value the
-- add-on measured, or the community estimate.
local function GetGain(measures, key, result, holiday)
    local slots = key and measures.slots[key]
    local samples = slots and slots[SlotName(result, holiday)]
    if samples and #samples > 0 then
        return Median(samples), true
    end
    return ESTIMATES[holiday and "holiday" or "normal"][result], false
end

local function MatchesNeeded(remaining, gain)
    if not (remaining and gain) or gain <= 0 then
        return nil
    end
    return math.max(1, math.ceil(remaining / gain))
end

-- A rank up guaranteed in one match (even a loss is enough) comes first,
-- then the most points for a win and a loss together, then Call to Arms.
local function IsBetter(a, b)
    local aSure, bSure = a.lossesNeeded == 1, b.lossesNeeded == 1
    if aSure ~= bSure then
        return aSure
    end
    local aPoints, bPoints = (a.win or 0) + (a.loss or 0), (b.win or 0) + (b.loss or 0)
    if aPoints ~= bPoints then
        return aPoints > bPoints
    end
    return (a.isHoliday and true or false) and not b.isHoliday
end

-- Set of the best battlegrounds to rank up, or nil when they're all worth
-- the same.
local function PickBest(list)
    local best
    for _, bg in ipairs(list) do
        if bg.winsNeeded and (not best or IsBetter(bg, best)) then
            best = bg
        end
    end
    if not best then
        return nil
    end
    local set, worseFound = {}, false
    for _, bg in ipairs(list) do
        if not bg.winsNeeded or IsBetter(best, bg) then
            worseFound = true
        else
            set[bg] = true
        end
    end
    return worseFound and set or nil
end

-- Everything the panel and the chat summary show.
local function BuildView()
    local v = {}
    local hidden
    v.state, hidden = GetRankState()
    v.list, v.all = GetBattlegrounds()
    v.holiday, v.holidaySource = GetHoliday(v.all)
    v.measures = BuildMeasures()
    local s = v.state
    local remaining = s and not s.isMax and not s.capped and s.remaining
    if remaining and remaining <= 0 then
        remaining = nil
    end
    for _, bg in ipairs(v.list) do
        bg.isHoliday = v.holiday ~= nil and bg.name == v.holiday.name
        bg.win, bg.winMeasured = GetGain(v.measures, bg.key, "win", bg.isHoliday)
        bg.loss, bg.lossMeasured = GetGain(v.measures, bg.key, "loss", bg.isHoliday)
        bg.winsNeeded = MatchesNeeded(remaining, bg.win)
        bg.lossesNeeded = MatchesNeeded(remaining, bg.loss)
    end
    v.best = PickBest(v.list)
    return v, hidden
end

-- Chat form of a value: estimates start with "~".
local function GainText(value, measured)
    if value == nil then
        return "?"
    end
    return (measured and "" or "~") .. FormatNumber(value)
end

-- Short form for the panel: "2W / 7L".
local function NeedText(bg)
    if not bg.winsNeeded then
        return L.NEED_NONE
    elseif bg.winsNeeded == 1 and bg.lossesNeeded == 1 then
        return L.NEED_ANY
    elseif bg.lossesNeeded then
        return L.NEED_BOTH:format(bg.winsNeeded, bg.lossesNeeded)
    end
    return L.NEED_WINS:format(bg.winsNeeded)
end

-- Long form for the chat: "2 wins or 7 losses".
local function NeedTextLong(bg)
    if not bg.winsNeeded then
        return nil
    elseif bg.winsNeeded == 1 and bg.lossesNeeded == 1 then
        return L.ANY_RESULT
    end
    local wins = (bg.winsNeeded == 1 and L.WIN_ONE or L.WIN_MANY):format(bg.winsNeeded)
    if not bg.lossesNeeded then
        return wins
    end
    return wins .. L.OR .. (bg.lossesNeeded == 1 and L.LOSS_ONE or L.LOSS_MANY):format(bg.lossesNeeded)
end

local function ResultText(result)
    if result == "win" then
        return L.RESULT_WIN
    elseif result == "loss" then
        return L.RESULT_LOSS
    elseif result == "draw" then
        return L.RESULT_DRAW
    elseif result == "left" then
        return L.RESULT_LEFT
    end
    return L.RESULT_UNKNOWN
end

-- Measured values grouped by battleground, Call to Arms and result.
local function BuildStats()
    local groups, list = {}, {}
    for _, match in ipairs(db.matches) do
        if IsLearnable(match) then
            local id = match.key .. ";" .. match.result .. ";" .. (match.cta and "1" or "0")
            local group = groups[id]
            if not group then
                group = {
                    key = match.key,
                    name = db.names[match.key] or match.bg or match.key,
                    result = match.result,
                    cta = match.cta and true or false,
                    gains = {},
                }
                groups[id] = group
                table.insert(list, group)
            end
            table.insert(group.gains, match.gain)
        end
    end
    for _, group in ipairs(list) do
        local sorted = SortedCopy(group.gains)
        group.n, group.min, group.max = #sorted, sorted[1], sorted[#sorted]
        group.median = Median(sorted)
    end
    table.sort(list, function(a, b)
        if a.name ~= b.name then
            return a.name < b.name
        elseif a.cta ~= b.cta then
            return not a.cta
        end
        return a.result == "win" and b.result ~= "win"
    end)
    return list
end

---------------------------------------------------------------------------
-- Panel
---------------------------------------------------------------------------
local panel = CreateFrame("Frame", "RankPointsForeverPanel", UIParent,
    BackdropTemplateMixin and "BackdropTemplate" or nil)
panel:SetSize(MIN_WIDTH, 100)
panel:Hide()
panel:SetMovable(true)
panel:EnableMouse(true)
panel:RegisterForDrag("LeftButton")
panel:SetClampedToScreen(true)

local BACKDROP = {
    bgFile   = "Interface\\Tooltips\\UI-Tooltip-Background",
    edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
    tile = true, tileSize = 16, edgeSize = 12,
    insets = { left = 3, right = 3, top = 3, bottom = 3 },
}

local function ApplyBackdrop(frame)
    if frame.SetBackdrop then
        frame:SetBackdrop(BACKDROP)
        frame:SetBackdropColor(0, 0, 0, 0.85)
        frame:SetBackdropBorderColor(1, 0.82, 0, 0.9)
    end
end

ApplyBackdrop(panel)

local icon = panel:CreateTexture(nil, "ARTWORK")
icon:SetSize(ICON_SIZE, ICON_SIZE)
icon:SetPoint("TOPLEFT", panel, "TOPLEFT", PADDING, -PADDING)

local title = panel:CreateFontString(nil, "OVERLAY", "GameFontNormal")
title:SetPoint("LEFT", icon, "RIGHT", 4, 0)
title:SetText(L.TITLE)

-- Points left for the next rank, on the right of the title.
local headline = panel:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
headline:SetPoint("RIGHT", panel, "TOPRIGHT", -(PADDING + 2), -(PADDING + ICON_SIZE / 2))

local function UpdateIcon()
    local faction = UnitFactionGroup and UnitFactionGroup("player")
    if faction == "Alliance" or faction == "Horde" then
        icon:SetTexture("Interface\\TargetingFrame\\UI-PVP-" .. faction)
    else
        icon:SetTexture("Interface\\TargetingFrame\\UI-PVP-FFA")
    end
    icon:SetTexCoord(0, 0.65625, 0, 0.65625)
end

-- Font strings are created on first use and reused, by kind.
local pools = {}

local function GetText(kind, index, template)
    local pool = pools[kind]
    if not pool then
        pool = {}
        pools[kind] = pool
    end
    local fs = pool[index]
    if not fs then
        fs = panel:CreateFontString(nil, "OVERLAY", template)
        pool[index] = fs
    end
    return fs
end

local function HideFrom(kind, index)
    local pool = pools[kind]
    if pool then
        for i = index, #pool do
            pool[i]:Hide()
        end
    end
end

local function SetText(fs, text, color)
    color = color or WHITE
    fs:SetText(text)
    fs:SetTextColor(color[1], color[2], color[3])
end

local function PlaceLeft(fs, x, y)
    fs:ClearAllPoints()
    fs:SetPoint("TOPLEFT", panel, "TOPLEFT", x, y)
    fs:Show()
end

-- Right-aligns a font string on a column edge measured from the panel's left side.
local function PlaceRight(fs, x, y)
    fs:ClearAllPoints()
    fs:SetPoint("TOPRIGHT", panel, "TOPLEFT", x, y)
    fs:Show()
end

-- Fills the panel and resizes it to fit: the next rank in the title row,
-- one row per battleground, then the weekly cap. Details are in the tooltip.
local function Layout(v)
    local left = PADDING + 2
    local s = v.state
    local right = PADDING + ICON_SIZE + 4 + title:GetStringWidth()

    if s and s.isMax then
        SetText(headline, L.MAX_SHORT, GOLD)
    elseif s and s.remaining then
        SetText(headline, L.RANK_IN:format(s.rank + 1, FormatNumber(s.remaining)), WHITE)
    else
        headline:SetText("")
    end
    if headline:GetText() and headline:GetText() ~= "" then
        headline:Show()
        right = right + 2 * COLUMN_GAP + headline:GetStringWidth()
    else
        headline:Hide()
    end
    local y = -(PADDING + ICON_SIZE + 6)

    -- Battlegrounds: a header row, then one row each.
    local showNeed = false
    for _, bg in ipairs(v.list) do
        showNeed = showNeed or bg.winsNeeded ~= nil
    end
    local columns = showNeed and 4 or 3
    local rows = {}
    if #v.list > 0 then
        table.insert(rows, {
            cells = { "", L.COL_WIN, L.COL_LOSS, L.COL_NEED },
            colors = { GOLD, GOLD, GOLD, GOLD },
        })
        for _, bg in ipairs(v.list) do
            table.insert(rows, {
                cells = {
                    bg.isHoliday and (STAR .. " " .. bg.name) or bg.name,
                    FormatNumber(bg.win),
                    FormatNumber(bg.loss),
                    NeedText(bg),
                },
                colors = {
                    bg.isHoliday and GOLD or WHITE,
                    bg.winMeasured and WHITE or GREY,
                    bg.lossMeasured and WHITE or GREY,
                    (v.best and v.best[bg]) and GREEN or WHITE,
                },
            })
        end
    end
    local widths = { 0, 0, 0, 0 }
    for r, row in ipairs(rows) do
        for c = 1, columns do
            local fs = GetText("cell" .. c, r, "GameFontHighlightSmall")
            SetText(fs, row.cells[c], row.colors[c])
            widths[c] = math.max(widths[c], fs:GetStringWidth())
        end
    end
    if #rows > 0 then
        local edges = { left }
        for c = 2, columns do
            edges[c] = (c == 2 and left + widths[1] or edges[c - 1]) + COLUMN_GAP + widths[c]
        end
        for r = 1, #rows do
            for c = 1, columns do
                local fs = pools["cell" .. c][r]
                if c == 1 then
                    PlaceLeft(fs, edges[1], y)
                else
                    PlaceRight(fs, edges[c], y)
                end
            end
            y = y - TABLE_ROW_HEIGHT
        end
        right = math.max(right, edges[columns])
    end
    for c = 1, 4 do
        HideFrom("cell" .. c, c <= columns and #rows + 1 or 1)
    end

    -- Footer: weekly cap, and what is missing.
    local footer = {}
    if not s then
        table.insert(footer, { L.NO_RANK_DATA, SOFT })
    else
        if #v.list == 0 then
            table.insert(footer, { L.NO_BATTLEGROUND, SOFT })
        elseif not v.holiday then
            table.insert(footer, { L.CTA_UNKNOWN, GREY })
        end
        if s.capped and not s.isMax then
            table.insert(footer, { L.CAP_FOOTER_DONE:format(FormatTime(SecondsUntilReset())), RED })
        elseif s.weekLeft and not s.isMax then
            table.insert(footer, { L.CAP_FOOTER:format(FormatNumber(s.weekLeft)), GREY })
        end
    end
    if #footer > 0 and #rows > 0 then
        y = y - 4
    end
    for i, line in ipairs(footer) do
        local fs = GetText("footer", i, "GameFontHighlightSmall")
        SetText(fs, line[1], line[2])
        PlaceLeft(fs, left, y)
        right = math.max(right, left + fs:GetStringWidth())
        y = y - TABLE_ROW_HEIGHT
    end
    HideFrom("footer", #footer + 1)

    panel:SetSize(math.ceil(math.max(MIN_WIDTH, right + PADDING + 2)), math.ceil(-y + PADDING - 2))
end

local function RefreshPanel()
    if not panel:IsVisible() then
        return
    end
    local v, hidden = BuildView()
    if hidden then
        -- In combat: keep the last values and retry afterwards.
        pendingRefresh = true
        return
    end
    Layout(v)
end

local function AddTooltipLine(label, value, color)
    color = color or GOLD
    GameTooltip:AddDoubleLine(label, value, color[1], color[2], color[3], 1, 1, 1)
end

local function AddTooltipNote(text)
    GameTooltip:AddLine(text, GREY[1], GREY[2], GREY[3], true)
end

panel:SetScript("OnShow", RefreshPanel)

panel:SetScript("OnEnter", function(self)
    local v = BuildView()
    local s = v.state
    GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
    GameTooltip:AddLine(L.TITLE, 1, 1, 1)
    if s then
        local season = CurrentSeason()
        if season and s.week then
            GameTooltip:AddLine(L.TT_SEASON_WEEK:format(season, s.week), SOFT[1], SOFT[2], SOFT[3])
        end
        if not s.isMax and s.threshold > 0 then
            AddTooltipLine(L.TT_PROGRESS:format(s.rank + 1),
                FormatNumber(s.earned) .. " / " .. FormatNumber(s.threshold))
        end
        if s.total then
            AddTooltipLine(L.TT_SEASON,
                FormatNumber(s.total) .. (s.capTotal and (" / " .. FormatNumber(s.capTotal)) or ""))
        end
        if s.capTotal and not s.isMax then
            AddTooltipLine(L.TT_WEEKLY_CAP,
                s.capped and L.TT_CAP_REACHED or L.TT_CAP_LEFT:format(FormatNumber(s.weekLeft or 0)))
        end
    end
    local reset = SecondsUntilReset()
    if reset then
        AddTooltipLine(L.TT_RESET, FormatTime(reset))
    end

    GameTooltip:AddLine(" ")
    AddTooltipLine(STAR .. " " .. L.CTA, v.holiday and v.holiday.name or L.TT_NONE)
    if v.holiday then
        AddTooltipNote(SourceText(v.holidaySource))
    end

    if #v.list > 0 then
        GameTooltip:AddLine(" ")
        for _, bg in ipairs(v.list) do
            local count = v.measures.counts[bg.key] or 0
            local parts = {}
            local minutes = AverageMinutes(v.measures, bg.key)
            if minutes then
                table.insert(parts, L.TT_MINUTES:format(minutes))
            end
            if count == 0 then
                table.insert(parts, L.TT_NOT_MEASURED)
            elseif count == 1 then
                table.insert(parts, L.TT_MEASURED_ONE)
            else
                table.insert(parts, L.TT_MEASURED:format(count))
            end
            AddTooltipLine(bg.name, table.concat(parts, ", "), bg.isHoliday and GOLD or SOFT)
        end
    end

    GameTooltip:AddLine(" ")
    AddTooltipNote(L.TT_COLORS)
    AddTooltipNote(L.TT_LEGEND)
    AddTooltipNote(L.TT_DATA:format(db and #db.matches or 0))
    AddTooltipNote(L.HINT_MOVE)
    GameTooltip:Show()
end)

panel:SetScript("OnLeave", function()
    GameTooltip:Hide()
end)

---------------------------------------------------------------------------
-- Position and attachment to the PvP window
---------------------------------------------------------------------------
-- The panel goes to the right of the character window's tabs, so it never
-- covers them; it follows them when the right pane is collapsed.
local function GetAnchor()
    if currentParentName == CANDIDATES[1] and not db.forcedFrame then
        local tabs = GetFrameByName(TABS_FRAME)
        if tabs then
            return tabs, DEFAULT_X, DEFAULT_Y
        end
    end
    return currentParent, FALLBACK_X, FALLBACK_Y
end

local function ApplyPosition()
    if not currentParent then
        return
    end
    local anchor, x, y = GetAnchor()
    local pos = db.positions[currentParentName]
    panel:ClearAllPoints()
    panel:SetPoint("TOPLEFT", anchor, "TOPRIGHT", pos and pos.x or x, pos and pos.y or y)
end

panel:SetScript("OnDragStart", function(self)
    if IsShiftKeyDown() and currentParent then
        self.isMoving = true
        self:StartMoving()
    end
end)

panel:SetScript("OnDragStop", function(self)
    if not self.isMoving then
        return
    end
    self.isMoving = false
    self:StopMovingOrSizing()
    if self.SetUserPlaced then
        self:SetUserPlaced(false)
    end
    local anchor = GetAnchor()
    local left, top = self:GetLeft(), self:GetTop()
    local anchorRight, anchorTop = anchor:GetRight(), anchor:GetTop()
    if left and top and anchorRight and anchorTop then
        db.positions[currentParentName] = {
            x = math.floor(left - anchorRight + 0.5),
            y = math.floor(top - anchorTop + 0.5),
        }
    end
    ApplyPosition()
end)

local function FindTarget()
    if db.forcedFrame then
        return GetFrameByName(db.forcedFrame), db.forcedFrame
    end
    for _, name in ipairs(CANDIDATES) do
        local f = GetFrameByName(name)
        if f then
            return f, name
        end
    end
    return nil
end

local function Attach()
    if not db then
        return
    end
    local target, name = FindTarget()
    if not target or target == currentParent then
        return
    end
    currentParent, currentParentName = target, name
    panel:SetParent(target)
    panel:SetFrameStrata(target:GetFrameStrata())
    panel:SetFrameLevel(math.min(target:GetFrameLevel() + 50, 9000))
    ApplyPosition()
    panel:Show()
    if not hookedFrames[target] then
        hookedFrames[target] = true
        target:HookScript("OnShow", function()
            ApplyPosition()
            RefreshPanel()
        end)
    end
    RefreshPanel()
end

local function Detach()
    currentParent, currentParentName = nil, nil
    panel:Hide()
    panel:SetParent(UIParent)
end

-- The PvP window may be created after the add-on loads: until the panel is
-- attached to it, check again every second, for a minute at most.
local watcher

local function WatchForTarget()
    Attach()
    if watcher or currentParent or not (C_Timer and C_Timer.NewTicker) then
        return
    end
    local tries = 0
    watcher = C_Timer.NewTicker(1, function()
        Attach()
        tries = tries + 1
        if currentParent or tries >= 60 then
            watcher:Cancel()
            watcher = nil
        end
    end)
end

---------------------------------------------------------------------------
-- Recording each battleground
---------------------------------------------------------------------------
-- Entering a battleground saves a snapshot: season total, rank, weekly
-- cap, Call to Arms, honorable kills of the day (it survives a /reload).
-- At the end of the match: result, duration, points already received and
-- the player's scoreboard line; the points are read again a few seconds
-- later, still on the scoreboard. After leaving, the total is read one last
-- time and the match is added to the record.
local Finalize

local function ScheduleFinalize(delay, isRetry)
    finalizeToken = finalizeToken + 1
    local token = finalizeToken
    if not (C_Timer and C_Timer.After) then
        Finalize(isRetry)
        return
    end
    C_Timer.After(delay, function()
        if token == finalizeToken then
            Finalize(isRetry)
        end
    end)
end

local function Report(match, gain, s, capped)
    local result = ResultText(match.result)
    if match.holiday then
        result = result .. ", " .. L.CTA_SHORT
    end
    local parts = { L.GAIN:format(match.name, result, "+" .. FormatNumber(gain)) }
    if match.startRank and s.rank > match.startRank then
        table.insert(parts, L.RANK_UP:format(s.rank))
    end
    if s.isMax then
        table.insert(parts, L.MAX_REACHED)
    elseif capped then
        table.insert(parts, L.CAPPED)
    elseif s.remaining then
        table.insert(parts, L.TO_GO:format(FormatNumber(s.remaining), s.rank + 1))
    end
    Print(table.concat(parts, " "))
end

-- The player's line of the scoreboard. Hidden while the match is running,
-- readable once it's over.
local function ReadScoreboard(match)
    if match.scoreRead or not (C_PvP and UnitGUID) then
        return
    end
    local guid = SafeCall(UnitGUID, "player")
    if not IsUsable(guid) then
        return
    end
    local info = SafeCall(C_PvP.GetScoreInfoByPlayerGuid, guid)
    if type(info) ~= "table" or IsSecret(info) then
        return
    end
    local kb, deaths, honor = Number(info.killingBlows), Number(info.deaths), Number(info.honorGained)
    if kb or deaths or honor then
        match.kb, match.deaths, match.honor = kb, deaths, honor
        match.scoreRead = true
    end
end

-- On the scoreboard: when the points arrive, how long after the end, and
-- report them right away.
local function ScoreboardCheck(report)
    local data = CharacterData()
    local match = data and data.pending
    if not (match and match.endedAt) or not InBattleground() then
        return
    end
    ReadScoreboard(match)
    local s = GetRankState()
    if not (s and s.total) then
        return
    end
    local gain = s.total - match.startTotal
    match.gainAtEnd = gain
    if gain ~= (match.gainInMatch or 0) and not match.creditDelay then
        match.creditDelay = math.max(time() - match.endedAt, 0)
    end
    if report and gain > 0 and not match.reported then
        match.reported = gain
        Report(match, gain, s, s.capped or s.isMax)
    end
end

local function AddMatch(data, match, s, gain, capped)
    local killsAfter = KillsToday()
    local kills
    if killsAfter and match.killsBefore and killsAfter >= match.killsBefore then
        kills = killsAfter - match.killsBefore
    end
    table.insert(db.matches, {
        time = time(),
        start = match.enteredAt,
        week = match.weekKey,
        season = match.season,
        seasonWeek = match.seasonWeek,
        char = CharacterId(data),
        level = match.level,
        faction = match.faction,
        bg = match.name,
        key = match.key,
        map = match.mapID,
        result = match.result,
        cta = match.holiday and true or false,
        ctaBG = match.holidayName,
        ctaSource = match.holidaySource,
        flags = match.flags,
        gain = gain,
        gainInMatch = match.gainInMatch,
        gainAtEnd = match.gainAtEnd,
        creditDelay = match.creditDelay,
        before = match.startTotal,
        after = s.total,
        rankBefore = match.startRank,
        rankAfter = s.rank,
        capRank = match.capRank,
        capTotal = match.capTotal,
        capped = capped,
        duration = match.duration,
        inBG = match.endedAt and (match.endedAt - match.enteredAt) or nil,
        hk = kills,
        kb = match.kb,
        deaths = match.deaths,
        honor = match.honor,
        build = GameBuild(),
    })
    while #db.matches > MAX_MATCHES do
        table.remove(db.matches, 1)
    end
    db.names[match.key] = match.name
end

-- isRetry: second and last attempt. force: read now, even from inside a
-- battleground (a new match is starting before the last one was recorded).
Finalize = function(isRetry, force)
    local data = CharacterData()
    local match = data and data.pending
    if not (match and match.result) then
        return
    end
    if not force and InBattleground() then
        return
    end
    local s = GetRankState()
    if not (s and s.total) then
        if not (isRetry or force) then
            ScheduleFinalize(RETRY_DELAY, true)
        else
            data.pending = nil
        end
        return
    end
    local gain = s.total - match.startTotal
    if gain == 0 and not (isRetry or force) and not (s.capped or s.isMax) then
        -- The points may arrive a little after the match.
        ScheduleFinalize(RETRY_DELAY, true)
        return
    end
    data.pending = nil
    if gain < 0 then
        return -- new season: nothing to compare
    end
    -- At the cap, part of the points may have been lost: recorded, but the
    -- panel doesn't use it.
    local capped = (s.capped or s.isMax) and true or nil
    AddMatch(data, match, s, gain, capped)
    if (match.result ~= "left" or gain > 0) and match.reported ~= gain then
        Report(match, gain, s, capped)
    end
    RefreshPanel()
end

-- isReconnect: the character is back in the same match after a /reload or a
-- reconnection, not entering a new one.
local function StartMatch(isReconnect)
    local data = CharacterData()
    if not data then
        return
    end
    local name, _, instanceID = GetInstance()
    local key = ResolveKey(instanceID, name)
    if not key then
        return
    end
    local match = data.pending
    if match then
        local fresh = match.enteredAt and time() - match.enteredAt < SAME_MATCH_DELAY
        if isReconnect and fresh and match.key == key then
            return
        end
        if match.result and fresh then
            Finalize(true, true) -- previous match not recorded yet
        end
        data.pending = nil
    end
    finalizeToken = finalizeToken + 1 -- cancels the timers of the previous match

    local s = GetRankState()
    local startTotal = (s and s.total) or lastTotal
    if not startTotal then
        return
    end
    local _, all = GetBattlegrounds()
    local holiday, source = GetHoliday(all)
    local hasName = IsUsable(name) and type(name) == "string" and name ~= ""
    data.pending = {
        key = key,
        name = hasName and name or key,
        mapID = PositiveNumber(instanceID),
        startTotal = startTotal,
        startRank = s and s.rank,
        capRank = s and s.capRank,
        capTotal = s and s.capTotal,
        season = CurrentSeason(),
        seasonWeek = s and s.week,
        weekKey = WeekKey(),
        level = PositiveNumber(UnitLevel and SafeCall(UnitLevel, "player")),
        faction = UnitFactionGroup and UnitFactionGroup("player"),
        holiday = holiday ~= nil and (holiday.key == key or (hasName and holiday.name == name)),
        holidayName = holiday and holiday.name,
        holidaySource = holiday and source,
        flags = GameFlags(all),
        killsBefore = KillsToday(),
        enteredAt = time(),
    }
    RecordWeek()
end

local function OnMatchComplete(winner, duration)
    local data = CharacterData()
    local match = data and data.pending
    if not match or match.result then
        return
    end
    if not IsUsable(winner) and C_PvP then
        winner = SafeCall(C_PvP.GetActiveMatchWinner)
    end
    local mine = MyTeamIndex()
    winner = Number(winner)
    if winner and mine then
        if winner == mine then
            match.result = "win"
        elseif winner == 0 or winner == 1 then
            match.result = "loss"
        else
            match.result = "draw"
        end
    else
        match.result = "unknown"
    end
    match.duration = PositiveNumber(duration)
    match.endedAt = time()
    local s = GetRankState()
    if s and s.total then
        match.gainInMatch = s.total - match.startTotal
    end
    ReadScoreboard(match)
    if C_Timer and C_Timer.After then
        for _, delay in ipairs(SCOREBOARD_CHECKS) do
            C_Timer.After(delay, function()
                local current = CharacterData()
                if current and current.pending == match then
                    ScoreboardCheck(true)
                end
            end)
        end
    end
end

local function OnEnteringWorld(isInitialLogin, isReloadingUi)
    InitDB()
    InitCharacter()
    local data = CharacterData()
    if not data then
        return
    end
    if InBattleground() then
        StartMatch(isInitialLogin or isReloadingUi)
    else
        GetRankState() -- remember the current total
        local match = data.pending
        if match then
            if match.enteredAt and time() - match.enteredAt < SAME_MATCH_DELAY * 2 then
                -- No result: the character left before the end. Still recorded.
                match.result = match.result or "left"
                ScheduleFinalize(FINALIZE_DELAY, false)
            else
                data.pending = nil
            end
        end
        local _, all = GetBattlegrounds()
        ScanCalendar(all)
        RecordWeek()
    end
    RefreshPanel()
end

---------------------------------------------------------------------------
-- Export
---------------------------------------------------------------------------
local function CsvField(value)
    if value == nil then
        return ""
    elseif type(value) == "boolean" then
        return value and "1" or "0"
    end
    value = tostring(value)
    if value:find('[,"\n]') then
        value = '"' .. value:gsub('"', '""') .. '"'
    end
    return value
end

-- Takes the fields as arguments: a table with missing values (nil) would
-- have an unreliable length.
local function CsvLine(...)
    local cells = {}
    for i = 1, select("#", ...) do
        cells[i] = CsvField((select(i, ...)))
    end
    return table.concat(cells, ",")
end

local function DateText(t)
    if type(t) ~= "number" then
        return nil
    end
    return date("%Y-%m-%d %H:%M", t)
end

local function WeekStart(key)
    if type(key) ~= "number" then
        return nil
    end
    return date("%Y-%m-%d", key - 7 * 86400)
end

-- The whole record as text: a summary, every battleground, every week and
-- the points each rank needs (read from the game).
local function BuildExport()
    local lines = {}
    local function add(line)
        table.insert(lines, line)
    end
    add(("# Rank Points Forever %s, data export"):format(AddonVersion()))
    add(("# exported %s, game %s, client %s"):format(date("%Y-%m-%d %H:%M"), GameBuild() or "?", GetLocale()))
    add("# gain: rank points of the match (season total after leaving minus season total when entering)")
    add("")

    add("[summary]")
    add("battleground,map_id,result,call_to_arms,matches,median,min,max")
    for _, group in ipairs(BuildStats()) do
        add(CsvLine(group.name, tonumber(group.key), group.result, group.cta,
            group.n, group.median, group.min, group.max))
    end
    add("")

    add("[matches]")
    add("end_time,week_start,season,season_week,character,level,faction,battleground,map_id,result,"
        .. "call_to_arms,cta_battleground,cta_source,game_holiday_flags,gain,gain_in_match,gain_at_scoreboard,"
        .. "credit_delay_s,total_before,total_after,rank_before,rank_after,cap_rank,cap_total,capped,"
        .. "duration_s,time_in_bg_s,honorable_kills,killing_blows,deaths,honor,game_build")
    for _, m in ipairs(db.matches) do
        add(CsvLine(
            DateText(m.time), WeekStart(m.week), m.season, m.seasonWeek, m.char, m.level, m.faction,
            m.bg, m.map, m.result, m.cta, m.ctaBG, m.ctaSource, m.flags, m.gain, m.gainInMatch,
            m.gainAtEnd, m.creditDelay, m.before, m.after, m.rankBefore, m.rankAfter, m.capRank,
            m.capTotal, m.capped and true or false, m.duration, m.inBG, m.hk, m.kb, m.deaths, m.honor,
            m.build))
    end
    add("")

    add("[weeks]")
    add("week_start,season,season_week,cap_rank,cap_total,call_to_arms,cta_source,game_holiday_flags,"
        .. "calendar_holidays,first_seen,last_seen")
    local keys = {}
    for key in pairs(db.weeks) do
        table.insert(keys, key)
    end
    table.sort(keys)
    for _, key in ipairs(keys) do
        local w = db.weeks[key]
        add(CsvLine(WeekStart(key), w.season, w.seasonWeek, w.capRank, w.capTotal, w.cta, w.ctaSource,
            w.gameFlags, w.calendar, DateText(w.firstSeen), DateText(w.lastSeen)))
    end
    add("")

    add("[ranks]")
    add("rank,total_points")
    local s = GetRankState()
    for rank = 1, (s and s.maxRank) or 14 do
        local total = TotalForRank(rank)
        if total then
            add(CsvLine(rank, total))
        end
    end
    return table.concat(lines, "\n"), #db.matches, #keys
end

local exportFrame

local function CreateExportFrame()
    local f = CreateFrame("Frame", "RankPointsForeverExport", UIParent,
        BackdropTemplateMixin and "BackdropTemplate" or nil)
    f:SetSize(640, 420)
    f:SetPoint("CENTER")
    f:SetFrameStrata("DIALOG")
    f:SetClampedToScreen(true)
    f:SetMovable(true)
    f:EnableMouse(true)
    f:RegisterForDrag("LeftButton")
    f:SetScript("OnDragStart", f.StartMoving)
    f:SetScript("OnDragStop", f.StopMovingOrSizing)
    ApplyBackdrop(f)
    f:Hide()

    local heading = f:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    heading:SetPoint("TOPLEFT", f, "TOPLEFT", 12, -12)
    heading:SetText(L.EXPORT_TITLE)

    local hint = f:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    hint:SetPoint("TOPLEFT", heading, "BOTTOMLEFT", 0, -4)
    hint:SetPoint("RIGHT", f, "RIGHT", -36, 0)
    hint:SetJustifyH("LEFT")
    hint:SetText(L.EXPORT_HINT)

    local close = CreateFrame("Button", nil, f, "UIPanelCloseButton")
    close:SetPoint("TOPRIGHT", f, "TOPRIGHT", -2, -2)

    local scroll = CreateFrame("ScrollFrame", "RankPointsForeverExportScroll", f, "UIPanelScrollFrameTemplate")
    scroll:SetPoint("TOPLEFT", f, "TOPLEFT", 12, -56)
    scroll:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", -32, 44)

    local edit = CreateFrame("EditBox", nil, scroll)
    edit:SetMultiLine(true)
    edit:SetAutoFocus(false)
    edit:SetFontObject(_G.ChatFontNormal or GameFontHighlightSmall)
    edit:SetWidth(590)
    pcall(edit.SetMaxLetters, edit, 0)
    pcall(edit.SetMaxBytes, edit, 0)
    edit:SetScript("OnEscapePressed", function()
        f:Hide()
    end)
    edit:SetScript("OnEditFocusGained", function(self)
        self:HighlightText()
    end)
    -- Read-only: typing puts the export back.
    edit:SetScript("OnTextChanged", function(self, userInput)
        if userInput then
            self:SetText(f.exportText or "")
            self:HighlightText()
        end
    end)
    scroll:SetScrollChild(edit)

    local selectAll = CreateFrame("Button", nil, f, "UIPanelButtonTemplate")
    selectAll:SetSize(150, 22)
    selectAll:SetPoint("BOTTOMLEFT", f, "BOTTOMLEFT", 12, 12)
    selectAll:SetText(L.EXPORT_SELECT)
    selectAll:SetScript("OnClick", function()
        edit:SetFocus()
        edit:HighlightText()
    end)

    local count = f:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    count:SetPoint("LEFT", selectAll, "RIGHT", 10, 0)

    f.edit, f.count = edit, count
    if type(UISpecialFrames) == "table" then
        table.insert(UISpecialFrames, "RankPointsForeverExport") -- Escape closes it
    end
    return f
end

local function ShowExport()
    exportFrame = exportFrame or CreateExportFrame()
    local text, matches, weeks = BuildExport()
    exportFrame.exportText = text
    exportFrame.edit:SetText(text)
    exportFrame.count:SetText(L.EXPORT_COUNT:format(matches, weeks))
    exportFrame:Show()
    exportFrame.edit:SetFocus()
    exportFrame.edit:HighlightText()
end

---------------------------------------------------------------------------
-- Events
---------------------------------------------------------------------------
local events = CreateFrame("Frame")
for _, event in ipairs({
    "ADDON_LOADED",
    "PLAYER_LOGIN",
    "PLAYER_ENTERING_WORLD",
    "PVP_MATCH_COMPLETE",                 -- end of a battleground: winner and duration
    "UPDATE_FACTION",                     -- rank points changed
    "MAJOR_FACTION_RENOWN_LEVEL_CHANGED", -- new rank
    "CALENDAR_UPDATE_EVENT_LIST",         -- calendar loaded: Call to Arms
    "PLAYER_REGEN_ENABLED",
}) do
    pcall(events.RegisterEvent, events, event)
end

events:SetScript("OnEvent", function(_, event, ...)
    if event == "ADDON_LOADED" then
        if ... == ADDON_NAME then
            InitDB()
        end
        Attach()
    elseif event == "PLAYER_LOGIN" then
        InitDB()
        InitCharacter()
        UpdateIcon()
        WatchForTarget()
        -- Loads the calendar, where the Call to Arms is listed.
        if C_Calendar and C_Calendar.OpenCalendar then
            pcall(C_Calendar.OpenCalendar)
        end
    elseif event == "PLAYER_ENTERING_WORLD" then
        OnEnteringWorld(...)
    elseif event == "PVP_MATCH_COMPLETE" then
        OnMatchComplete(...)
    elseif event == "CALENDAR_UPDATE_EVENT_LIST" then
        if not InBattleground() then
            local _, all = GetBattlegrounds()
            ScanCalendar(all)
            RecordWeek()
        end
        RefreshPanel()
    elseif event == "PLAYER_REGEN_ENABLED" then
        if pendingRefresh then
            pendingRefresh = false
            RefreshPanel()
        end
    else
        GetRankState() -- remember the current total
        ScoreboardCheck(false)
        RefreshPanel()
    end
end)

---------------------------------------------------------------------------
-- Slash commands
---------------------------------------------------------------------------
local function PrintSummary()
    local v = BuildView()
    local s = v.state
    if not s then
        Print(L.NO_RANK_DATA)
    elseif s.isMax then
        Print(L.MAX_REACHED)
    else
        local parts = {}
        if s.remaining then
            table.insert(parts, L.SUMMARY_RANK:format(FormatNumber(s.remaining), s.rank + 1))
        end
        if s.capped then
            table.insert(parts, L.SUMMARY_CAPPED:format(FormatTime(SecondsUntilReset())))
        elseif s.weekLeft then
            table.insert(parts, L.SUMMARY_CAP:format(FormatNumber(s.weekLeft)))
        end
        if #parts > 0 then
            Print(table.concat(parts, " "))
        end
    end
    if #v.list == 0 then
        Print(L.NO_BATTLEGROUND)
        return
    end
    local bestNames = {}
    for _, bg in ipairs(v.list) do
        local line = L.SUMMARY_ROW:format(bg.name .. (bg.isHoliday and L.CTA_TAG or ""),
            GainText(bg.win, bg.winMeasured), GainText(bg.loss, bg.lossMeasured))
        local need = NeedTextLong(bg)
        if need then
            line = line .. L.SUMMARY_NEED:format(need)
        end
        Print(line)
        if v.best and v.best[bg] then
            table.insert(bestNames, bg.name)
        end
    end
    if #bestNames > 0 then
        Print(L.BEST:format(table.concat(bestNames, ", ")))
    end
    if not v.holiday then
        Print(L.CTA_NOW_NONE .. " " .. L.CTA_HELP)
    end
    if not currentParentName then
        Print(L.NOT_FOUND)
    end
end

local function HolidayCommand(arg)
    local _, all = GetBattlegrounds()
    arg = (arg or ""):lower()
    if arg == "" then
        local holiday, source = GetHoliday(all)
        if holiday then
            Print(L.CTA_NOW:format(holiday.name, SourceText(source)))
        else
            Print(L.CTA_NOW_NONE)
        end
        for i, bg in ipairs(all) do
            Print(("%d. %s"):format(i, bg.name))
        end
        Print(L.CTA_HELP)
        Print(L.CTA_HELP2)
        return
    end
    if arg == "auto" then
        db.holiday = nil
        Print(L.CTA_AUTO)
    elseif arg == "none" or arg == "aucun" then
        db.holiday = { expires = NextResetTime() }
        Print(L.CTA_SET_NONE)
    else
        local chosen = all[tonumber(arg) or 0]
        if not chosen then
            for _, bg in ipairs(all) do
                if bg.name:lower():find(arg, 1, true) then
                    chosen = bg
                    break
                end
            end
        end
        if not chosen then
            Print(L.CTA_ERR)
            return
        end
        db.holiday = { name = chosen.name, expires = NextResetTime() }
        Print(L.CTA_SET:format(chosen.name))
    end
    RecordWeek()
    RefreshPanel()
end

local function MatchesText(n)
    return n == 1 and L.MATCHES_ONE or L.MATCHES_MANY:format(n)
end

local function PrintStats()
    local stats = BuildStats()
    if #stats == 0 then
        Print(L.STATS_NONE)
        return
    end
    Print(L.STATS_HEADER:format(#db.matches))
    for _, group in ipairs(stats) do
        local label = group.name .. (group.cta and (", " .. L.CTA_SHORT) or "") .. ", " .. ResultText(group.result)
        if group.min == group.max then
            Print(L.STATS_ROW:format(label, FormatNumber(group.median), MatchesText(group.n)))
        else
            Print(L.STATS_ROW_RANGE:format(label, FormatNumber(group.median), MatchesText(group.n),
                FormatNumber(group.min), FormatNumber(group.max)))
        end
    end
    Print(L.STATS_EXPORT)
end

local function PrintLog()
    local data = CharacterData()
    local id = data and data.id
    local shown = 0
    for i = #db.matches, 1, -1 do
        local m = db.matches[i]
        if m.char == id then
            if shown == 0 then
                Print(L.LOG_HEADER)
            end
            local result = ResultText(m.result)
            if m.cta then
                result = result .. ", " .. L.CTA_SHORT
            end
            Print(("%s  %s (%s)%s+%s%s"):format(m.time and date(L.DATE_FORMAT, m.time) or "?", m.bg or "?",
                result, L.COLON, FormatNumber(m.gain), m.capped and L.LOG_CAPPED or ""))
            shown = shown + 1
            if shown >= 10 then
                break
            end
        end
    end
    if shown == 0 then
        Print(L.LOG_EMPTY)
    end
end

SLASH_RANKPOINTSFOREVER1 = "/rpf"
SLASH_RANKPOINTSFOREVER2 = "/rankpoints"

SlashCmdList.RANKPOINTSFOREVER = function(msg)
    InitDB()
    InitCharacter()
    local command, rest = (msg or ""):match("^%s*(%S*)%s*(.-)%s*$")
    command = (command or ""):lower()

    if command == "" then
        PrintSummary()
    elseif command == "cta" or command == "holiday" or command == "appel" or command == "semaine" then
        HolidayCommand(rest)
    elseif command == "stats" then
        PrintStats()
    elseif command == "export" then
        ShowExport()
    elseif command == "log" then
        PrintLog()
    elseif command == "forget" then
        db.displayFrom = time()
        Print(L.FORGET_DONE)
        RefreshPanel()
    elseif command == "clear" then
        if rest:lower() == "confirm" then
            db.matches, db.weeks, db.displayFrom = {}, {}, nil
            Print(L.CLEAR_DONE)
            RefreshPanel()
        else
            Print(L.CLEAR_ASK:format(#db.matches))
        end
    elseif command == "reset" then
        db.positions = {}
        ApplyPosition()
        Print(L.RESET_DONE)
    elseif command == "attach" then
        if rest == "" then
            Print(L.ATTACH_ARG)
        elseif not GetFrameByName(rest) then
            Print(L.ATTACH_ERR:format(rest))
        else
            db.forcedFrame = rest
            Detach()
            WatchForTarget()
            Print(L.ATTACH_OK:format(rest))
        end
    elseif command == "auto" then
        db.forcedFrame = nil
        Detach()
        WatchForTarget()
        Print(L.AUTO_DONE)
    elseif command == "where" then
        if currentParentName then
            Print(L.SHOWN_ON:format(currentParentName))
        else
            Print(L.NOT_FOUND)
        end
    else
        for _, line in ipairs(L.HELP) do
            Print(line)
        end
    end
end
