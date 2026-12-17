local addonName, ns = ...

local STRINGS = {
    enUS = {
        ADDON_SUBTITLE = "Dynamic quest mob bar with target, ping (if enabled in game), and raid marker.",
        HEADER_DRAG = "Quest Mobs",
        EMPTY_HINT = "Quest mobs appear here",
        SEC_BEHAVIOR = "Behavior & Target Actions",
        SEC_LAYOUT = "Bar & Timer",

        OPT_ENABLED = "Enable Addon",
        OPT_LOCKED = "Lock Bar (Shift+drag still moves it)",
        OPT_PING_ENABLED = "Send ping on click",
        OPT_PING_HINT = "(Only if the client has a ping system)",
        OPT_PING_TYPE = "Ping Type",
        OPT_MARKER_ENABLED = "Set raid marker on click",
        OPT_MARKER = "Marker",
        OPT_ROTATE_MARKERS = "Cycle raid markers (1-8)",
        OPT_SKIP_TAPPED = "Do not mark already tapped mobs",
        OPT_LANGUAGE = "Language",
        OPT_DEBUG = "Show debug messages in chat",
        OPT_ORIENTATION = "Orientation",
        OPT_TIMEOUT = "Remove when unseen for (sec, 0 = never)",
        OPT_MAX_BUTTONS = "Max Buttons",
        OPT_BUTTON_SIZE = "Button Size",
        OPT_SCALE = "Bar Scale (%)",
        OPT_SPACING = "Button Spacing",

        PING_auto = "Auto (Smart)",
        PING_attack = "Attack",
        PING_warning = "Warning",
        PING_assist = "Assist",
        PING_onmyway = "On My Way",

        MARKER_1 = "Star",
        MARKER_2 = "Circle",
        MARKER_3 = "Diamond",
        MARKER_4 = "Triangle",
        MARKER_5 = "Moon",
        MARKER_6 = "Square",
        MARKER_7 = "Cross",
        MARKER_8 = "Skull",

        ORIENT_HORIZONTAL = "Horizontal",
        ORIENT_VERTICAL = "Vertical",

        LANG_AUTO = "Auto (Client)",
        LANG_deDE = "Deutsch",
        LANG_enUS = "English",

        BTN_TEST = "Toggle Test Mobs",
        BTN_RESET = "Reset Position",
        SLASH_HINT = "Commands: /aqtm, /aqtm test, /aqtm lock, /aqtm add, /aqtm scale, /aqtm size, /aqtm ping, /aqtm plates, /aqtm nearby, /aqtm scan, /aqtm apicheck, /aqtm forget",

        TT_LEFT_TARGET = "Left-click: Target",
        TT_PLUS_PING = " + Ping",
        TT_PLUS_MARKER = " + Marker",
        TT_RIGHT_DISMISS = "Right-click: Remove from bar",
        TT_SHIFT_DRAG = "Shift+drag: Move bar",

        MSG_LOCKED = "Bar locked.",
        MSG_UNLOCKED = "Bar unlocked.",
        MSG_PING_ON = "Ping: ON",
        MSG_PING_OFF = "Ping: OFF",
        MSG_DEBUG_ON = "Debug: ON",
        MSG_DEBUG_OFF = "Debug: OFF",
        MSG_POS_RESET = "Position reset.",
        MSG_SCALE = "Bar scale: %d%% (/aqtm scale 50-200)",
        MSG_SIZE = "Button size: %d (/aqtm size 24-96)",
        MANUAL_TITLE = "Added manually",
        MSG_ADDED = "Added to the bar: %s",
        MSG_ADD_ALREADY = "Already on the bar: %s",
        MSG_ADD_NO_TARGET = "No hostile target. Use /aqtm add with a hostile NPC targeted, or /aqtm add Name1 Name2 (names with spaces in \"quotes\" or separated by commas).",
        MSG_ADD_COMBAT = "The bar updates after combat.",
        MSG_TEST_ON_NEARBY = "Test mode enabled (%d nearby mob(s) added).",
        MSG_TEST_ON_FALLBACK = "Test mode enabled (no nearby mobs found, using dummy mobs).",
        MSG_TEST_OFF = "Test mode disabled.",

        TEST_QUEST_TITLE = "Test Quest",
        TEST_OBJECTIVE = "Test Target",

        MSG_PING_UNAVAILABLE = "Note: this client has no ping system, /ping is left out.",
        MSG_NOT_IN_COMBAT = "Not possible in combat.",
        MSG_SCAN_NO_UNIT = "No target or mouseover unit.",
        MSG_FORGOT = "Learned mob assignments deleted.",
        OPT_AUTO_PLATES = "Turn on enemy nameplates (needed for detection)",
        MSG_PLATES_ENABLED = "Enemy nameplates turned on - without them only target/mouseover mobs are detected.",
        MSG_ACTION_BLOCKED = "The game blocked a protected action: %s - please report this to the addon author.",
        MSG_PLATES_OFF = "Enemy nameplates are off: only your target/mouseover can be detected. Press V or use /aqtm plates.",
    },

    deDE = {
        ADDON_SUBTITLE = "Dynamische Questmob-Leiste mit Target, Ping (sofern im Spiel aktiv) und Raid-Marker.",
        HEADER_DRAG = "Questmobs",
        EMPTY_HINT = "Hier erscheinen Questmobs",
        SEC_BEHAVIOR = "Verhalten & Ziel-Aktionen",
        SEC_LAYOUT = "Leiste & Timer",

        OPT_ENABLED = "Addon aktivieren",
        OPT_LOCKED = "Leiste sperren (Shift+Ziehen verschiebt trotzdem)",
        OPT_PING_ENABLED = "Ping beim Anklicken senden",
        OPT_PING_HINT = "(Nur wenn der Client ein Ping-System hat)",
        OPT_PING_TYPE = "Ping-Typ",
        OPT_MARKER_ENABLED = "Raid-Marker beim Klick setzen",
        OPT_MARKER = "Marker",
        OPT_ROTATE_MARKERS = "Raid-Marker durchrotieren (1-8)",
        OPT_SKIP_TAPPED = "Bereits getaggte Mobs nicht markieren",
        OPT_LANGUAGE = "Sprache",
        OPT_DEBUG = "Debug-Meldungen im Chat anzeigen",
        OPT_ORIENTATION = "Ausrichtung",
        OPT_TIMEOUT = "Entfernen, wenn nicht gesehen (Sek., 0 = nie)",
        OPT_MAX_BUTTONS = "Max. Buttons",
        OPT_BUTTON_SIZE = "Button-Groesse",
        OPT_SCALE = "Skalierung der Leiste (%)",
        OPT_SPACING = "Abstand zwischen Buttons",

        PING_auto = "Auto (Smart)",
        PING_attack = "Angreifen (Attack)",
        PING_warning = "Warnung (Warning)",
        PING_assist = "Unterstuetzen (Assist)",
        PING_onmyway = "Unterwegs (On My Way)",

        MARKER_1 = "Stern",
        MARKER_2 = "Kreis",
        MARKER_3 = "Diamant",
        MARKER_4 = "Dreieck",
        MARKER_5 = "Mond",
        MARKER_6 = "Quadrat",
        MARKER_7 = "Kreuz",
        MARKER_8 = "Totenkopf",

        ORIENT_HORIZONTAL = "Horizontal",
        ORIENT_VERTICAL = "Vertikal",

        LANG_AUTO = "Auto (Client)",
        LANG_deDE = "Deutsch",
        LANG_enUS = "English",

        BTN_TEST = "Test-Mobs umschalten",
        BTN_RESET = "Position zuruecksetzen",
        SLASH_HINT = "Befehle: /aqtm, /aqtm test, /aqtm lock, /aqtm add, /aqtm scale, /aqtm size, /aqtm ping, /aqtm plates, /aqtm nearby, /aqtm scan, /aqtm apicheck, /aqtm forget",

        TT_LEFT_TARGET = "Linksklick: Anvisieren",
        TT_PLUS_PING = " + Ping",
        TT_PLUS_MARKER = " + Marker",
        TT_RIGHT_DISMISS = "Rechtsklick: Aus Leiste entfernen",
        TT_SHIFT_DRAG = "Shift+Ziehen: Leiste verschieben",

        MSG_LOCKED = "Leiste gesperrt.",
        MSG_UNLOCKED = "Leiste entsperrt.",
        MSG_PING_ON = "Ping: AN",
        MSG_PING_OFF = "Ping: AUS",
        MSG_DEBUG_ON = "Debug: AN",
        MSG_DEBUG_OFF = "Debug: AUS",
        MSG_POS_RESET = "Position zurueckgesetzt.",
        MSG_SCALE = "Skalierung: %d%% (/aqtm scale 50-200)",
        MSG_SIZE = "Button-Groesse: %d (/aqtm size 24-96)",
        MANUAL_TITLE = "Manuell hinzugefuegt",
        MSG_ADDED = "Zur Leiste hinzugefuegt: %s",
        MSG_ADD_ALREADY = "Schon in der Leiste: %s",
        MSG_ADD_NO_TARGET = "Kein feindliches Ziel. Ziele einen feindlichen NPC an und nutze /aqtm add, oder /aqtm add Name1 Name2 (Namen mit Leerzeichen in \"Anfuehrungszeichen\" oder mit Komma trennen).",
        MSG_ADD_COMBAT = "Die Leiste wird nach dem Kampf aktualisiert.",
        MSG_TEST_ON_NEARBY = "Test-Modus aktiviert (%d Mob(s) aus der Naehe hinzugefuegt).",
        MSG_TEST_ON_FALLBACK = "Test-Modus aktiviert (keine Mobs in der Naehe gefunden, nutze Platzhalter-Mobs).",
        MSG_TEST_OFF = "Test-Modus deaktiviert.",

        TEST_QUEST_TITLE = "Test-Quest",
        TEST_OBJECTIVE = "Test-Ziel",

        MSG_PING_UNAVAILABLE = "Hinweis: Dieser Client hat kein Ping-System, /ping wird weggelassen.",
        MSG_NOT_IN_COMBAT = "Im Kampf nicht moeglich.",
        MSG_SCAN_NO_UNIT = "Kein Ziel und keine Mouseover-Einheit.",
        MSG_FORGOT = "Gelernte Mob-Zuordnungen geloescht.",
        OPT_AUTO_PLATES = "Feindliche Namensplaketten einschalten (noetig zur Erkennung)",
        MSG_PLATES_ENABLED = "Feindliche Namensplaketten eingeschaltet - ohne sie werden nur Ziel/Mouseover erkannt.",
        MSG_ACTION_BLOCKED = "Das Spiel hat eine geschuetzte Aktion blockiert: %s - bitte an den Addon-Autor melden.",
        MSG_PLATES_OFF = "Feindliche Namensplaketten sind aus: nur Ziel/Mouseover koennen erkannt werden. Taste V oder /aqtm plates.",
    },
}

function ns.GetActiveLocale()
    if ns.db and ns.db.language and ns.db.language ~= "AUTO" then
        if STRINGS[ns.db.language] then
            return ns.db.language
        end
    end
    local clientLocale = GetLocale and GetLocale() or "enUS"
    if clientLocale == "deDE" then
        return "deDE"
    end
    return "enUS"
end

ns.L = setmetatable({}, {
    __index = function(_, key)
        local loc = ns.GetActiveLocale()
        local tbl = STRINGS[loc] or STRINGS.enUS
        return tbl[key] or STRINGS.enUS[key] or tostring(key)
    end,
})
