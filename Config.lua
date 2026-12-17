local addonName, ns = ...

ns.addonName = addonName
ns.DEFAULTS = {
    enabled = true,
    locked = false,
    language = "AUTO",        -- "AUTO", "enUS", "deDE"

    pingEnabled = false,      -- nur wirksam, wenn der Client ein Ping-System hat
    pingType = "auto",        -- "auto", "attack", "warning", "assist", "onmyway"

    raidMarkerEnabled = true, -- Marker beim Klick auf einen Button setzen
    raidMarker = 8,           -- 8 = Totenkopf
    rotateMarkers = false,
    skipTapped = true,        -- Mobs, die schon jemand anderem gehoeren, nicht markieren

    autoEnablePlates = true,  -- feindliche Namensplaketten einschalten (noetig, um Mobs in der Naehe zu sehen)

    timeoutSeconds = 300,     -- Sekunden ohne Sichtkontakt bis zum Entfernen, 0 = nie
    maxButtons = 8,
    buttonSize = 44,
    spacing = 3,
    orientation = "HORIZONTAL", -- "HORIZONTAL" | "VERTICAL"
    scale = 1.0,
    point = "CENTER",
    relativePoint = "CENTER",
    x = 0,
    y = -180,
    debug = false,
}

function ns.Print(msg)
    DEFAULT_CHAT_FRAME:AddMessage("|cff33ccff[AutoQuestTargetMark]|r " .. tostring(msg))
end

function ns.Debug(msg)
    if ns.db and ns.db.debug then
        DEFAULT_CHAT_FRAME:AddMessage("|cff999999[AQTM Debug]|r " .. tostring(msg))
    end
end

---------------------------------------------------------------------------
-- Secret-Value-sichere Helfer (WoW: Forever nutzt die Midnight-Regeln:
-- Vergleiche/Arithmetik auf "secret" Werten werfen Fehler).
---------------------------------------------------------------------------

function ns.IsSecret(val)
    return type(issecretvalue) == "function" and issecretvalue(val) and true or false
end

function ns.SafeString(val)
    if val == nil or ns.IsSecret(val) then
        return nil
    end
    local t = type(val)
    if t == "string" then
        return val
    elseif t == "number" then
        return tostring(val)
    end
    return nil
end

-- Ruft fn geschuetzt auf. Rueckgabe: true/false, oder nil wenn unbekannt (Fehler/secret).
function ns.SafeBool(fn, ...)
    if type(fn) ~= "function" then
        return nil
    end
    local ok, val = pcall(fn, ...)
    if not ok or ns.IsSecret(val) then
        return nil
    end
    return val and true or false
end

function ns.SafeUnitName(unit)
    if not UnitName then
        return nil
    end
    local ok, name = pcall(UnitName, unit)
    if not ok then
        return nil
    end
    return ns.SafeString(name)
end

-- Lebender, angreifbarer NPC? Unbekannt (secret) zaehlt als "nein".
function ns.IsAttackableNPC(unit)
    if not unit then
        return false
    end
    if ns.SafeBool(UnitExists, unit) ~= true then
        return false
    end
    if ns.SafeBool(UnitIsPlayer, unit) ~= false then
        return false
    end
    if ns.SafeBool(UnitIsDeadOrGhost, unit) ~= false then
        return false
    end
    if ns.SafeBool(UnitCanAttack, "player", unit) ~= true then
        return false
    end
    return true
end

-- true = hat Marker, false = hat keinen, nil = unbekannt.
-- Truthiness funktioniert auch bei secret Zahlen, Vergleiche nicht.
function ns.UnitHasRaidMarker(unit)
    if not GetRaidTargetIndex then
        return nil
    end
    local ok, result = pcall(function()
        if GetRaidTargetIndex(unit) then
            return true
        end
        return false
    end)
    if not ok then
        return nil
    end
    return result
end

-- Lesbarer Marker-Index (1-8) oder nil.
function ns.ReadRaidMarker(unit)
    if not GetRaidTargetIndex then
        return nil
    end
    local ok, idx = pcall(GetRaidTargetIndex, unit)
    if not ok or idx == nil or ns.IsSecret(idx) or type(idx) ~= "number" then
        return nil
    end
    if idx >= 1 and idx <= 8 then
        return idx
    end
    return nil
end

function ns.InitDB()
    if type(AutoQuestTargetMarkDB) ~= "table" then
        AutoQuestTargetMarkDB = {}
    end
    for k, v in pairs(ns.DEFAULTS) do
        if AutoQuestTargetMarkDB[k] == nil then
            AutoQuestTargetMarkDB[k] = v
        end
    end
    -- Migration: alter Standard (60 s) war zu kurz -> neuer Standard
    if (AutoQuestTargetMarkDB.dbVersion or 1) < 2 then
        if AutoQuestTargetMarkDB.timeoutSeconds == 60 then
            AutoQuestTargetMarkDB.timeoutSeconds = ns.DEFAULTS.timeoutSeconds
        end
        AutoQuestTargetMarkDB.dbVersion = 2
    end
    if type(AutoQuestTargetMarkDB.learned) ~= "table" then
        AutoQuestTargetMarkDB.learned = {}
    end
    ns.db = AutoQuestTargetMarkDB
end
