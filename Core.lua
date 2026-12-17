local addonName, ns = ...

ns.trackedMobs = {}
ns.quests = {}          -- [questID] = { questID, title, isComplete, objectives = { [key] = { finished, type } } }
ns.questIDByTitle = {}
ns.testMode = false

local playerName, playerSurname
local negativeCache = {} -- [mobName] = GetTime() des letzten Scans ohne offenes Ziel
local dismissedUntil = {} -- [mobName] = GetTime(), bis zu der ein per Rechtsklick entfernter Mob ignoriert wird
local NEGATIVE_TTL = 3
local nextMarkerIndex = 8

local function LineType(name, fallback)
    if Enum and Enum.TooltipDataLineType and Enum.TooltipDataLineType[name] then
        return Enum.TooltipDataLineType[name]
    end
    return fallback
end
-- 17/8/18 sind im Forever-Client 1.60.1 bestaetigt.
local LINE_QUEST_OBJECTIVE = LineType("QuestObjective", 8)
local LINE_QUEST_TITLE = LineType("QuestTitle", 17)
local LINE_QUEST_PLAYER = LineType("QuestPlayer", 18)

---------------------------------------------------------------------------
-- Hilfsfunktionen
---------------------------------------------------------------------------

-- "5/8 Gestohlenes Buch", " - Kobold getoetet: 3/10", "Ziel (45%)" -> stabiler Schluessel ohne Zaehler
function ns.ObjectiveKey(text)
    if type(text) ~= "string" then
        return nil
    end
    local s = text
    s = s:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")
    s = s:gsub("^%s*[-*]%s*", "")
    s = s:gsub("%d+%s*/%s*%d+", "")
    s = s:gsub("%(?%d+%%%)?", "")
    s = s:gsub("[:%s]+$", "")
    s = s:gsub("^[:%s]+", "")
    s = s:gsub("%s+", " ")
    s = s:lower()
    if s == "" then
        return nil
    end
    return s
end

local function CleanObjectiveText(text)
    if type(text) ~= "string" then
        return nil
    end
    return (text:gsub("^%s*[-*]%s*", ""))
end

local function ExtractCreatureID(unit)
    if not UnitGUID then
        return nil
    end
    local ok, guid = pcall(UnitGUID, unit)
    if not ok then
        return nil
    end
    guid = ns.SafeString(guid)
    if not guid then
        return nil
    end
    local unitType, _, _, _, _, npcID = strsplit("-", guid)
    if unitType == "Creature" or unitType == "Vehicle" then
        return tonumber(npcID)
    end
    return nil
end

local function UpdatePlayerName()
    local ok, name, surname = pcall(UnitName, "player")
    if ok then
        playerName = ns.SafeString(name)
        playerSurname = ns.SafeString(surname)
    end
end

-- Forever: UnitName("player") liefert Vorname + Nachname getrennt; die QuestPlayer-Zeile
-- im Tooltip kann "Vorname", "Vorname Nachname" oder "Vorname-Nachname" enthalten.
function ns.IsOwnName(text)
    if not playerName or not text then
        return true -- im Zweifel als eigene Zeile werten
    end
    if text == playerName then
        return true
    end
    if text:sub(1, #playerName) == playerName then
        local nextChar = text:sub(#playerName + 1, #playerName + 1)
        if nextChar == " " or nextChar == "-" then
            return true
        end
    end
    if playerSurname and playerSurname ~= "" then
        if text == playerName .. " " .. playerSurname or text == playerName .. "-" .. playerSurname then
            return true
        end
    end
    return false
end

---------------------------------------------------------------------------
-- Questlog (nur moderne API: GetQuestLogTitle/GetNumQuestLogEntries gibt es in Forever nicht mehr)
---------------------------------------------------------------------------

local function QuestInLog(questID)
    if not questID then
        return false
    end
    if ns.quests[questID] then
        return true
    end
    -- Quests unter eingeklappten/versteckten Ueberschriften
    if C_QuestLog and C_QuestLog.GetLogIndexForQuestID then
        local ok, idx = pcall(C_QuestLog.GetLogIndexForQuestID, questID)
        if ok and idx ~= nil and not ns.IsSecret(idx) then
            return true
        end
    end
    return false
end

local function ReadQuest(info)
    local qid = info.questID
    if ns.IsSecret(qid) or type(qid) ~= "number" or qid <= 0 then
        return nil
    end
    local isComplete = false
    if C_QuestLog.IsComplete then
        isComplete = ns.SafeBool(C_QuestLog.IsComplete, qid) == true
    end
    local q = {
        questID = qid,
        title = ns.SafeString(info.title),
        isComplete = isComplete,
        objectives = {},
    }
    if C_QuestLog.GetQuestObjectives then
        local ok, objs = pcall(C_QuestLog.GetQuestObjectives, qid)
        if ok and type(objs) == "table" then
            for _, obj in ipairs(objs) do
                local key = ns.ObjectiveKey(ns.SafeString(obj.text))
                if key then
                    local finished = false
                    if not ns.IsSecret(obj.finished) then
                        finished = obj.finished and true or false
                    end
                    q.objectives[key] = { finished = finished, type = ns.SafeString(obj.type) }
                end
            end
        end
    end
    return q
end

function ns.RefreshQuestLog()
    if not (C_QuestLog and C_QuestLog.GetNumQuestLogEntries and C_QuestLog.GetInfo) then
        return
    end
    local quests, byTitle = {}, {}
    local okNum, numEntries = pcall(C_QuestLog.GetNumQuestLogEntries)
    if not okNum or ns.IsSecret(numEntries) or type(numEntries) ~= "number" then
        return
    end
    for i = 1, numEntries do
        local ok, info = pcall(C_QuestLog.GetInfo, i)
        if ok and type(info) == "table" and not info.isHeader and not info.isHidden then
            local okQ, q = pcall(ReadQuest, info)
            if okQ and q then
                quests[q.questID] = q
                if q.title then
                    byTitle[q.title] = q.questID
                end
            end
        end
    end
    ns.quests = quests
    ns.questIDByTitle = byTitle
end

-- questID == false: Quest-Titel gesehen, aber nicht unsere Quest.
local function IsEntryNeeded(entry)
    if entry.isTest or entry.isManual then
        return true
    end
    if entry.questID == false then
        return false
    end
    if not entry.questID then
        return true
    end
    local q = ns.quests[entry.questID]
    if not q then
        return QuestInLog(entry.questID)
    end
    if q.isComplete then
        return false
    end
    if entry.objectiveKey then
        local obj = q.objectives[entry.objectiveKey]
        if obj and obj.finished then
            return false
        end
    end
    return true
end
ns.IsEntryNeeded = IsEntryNeeded

function ns.PruneCompletedQuests()
    local changed = false
    for name, entry in pairs(ns.trackedMobs) do
        if not IsEntryNeeded(entry) then
            ns.Debug("Quest/Ziel erledigt, entferne: " .. name)
            ns.trackedMobs[name] = nil
            changed = true
        end
    end
    if changed then
        ns.RequestBarUpdate()
    end
end

---------------------------------------------------------------------------
-- Gelernte Zuordnung Questziel -> Mobname (funktioniert auch im Kampf,
-- wenn der Tooltip "secret" ist)
---------------------------------------------------------------------------

local function Learn(match, name)
    if not ns.db or not match.questID or not match.objectiveKey then
        return
    end
    local learned = ns.db.learned
    local byQuest = learned[match.questID]
    if type(byQuest) ~= "table" then
        byQuest = {}
        learned[match.questID] = byQuest
    end
    local names = byQuest[match.objectiveKey]
    if type(names) ~= "table" then
        names = {}
        byQuest[match.objectiveKey] = names
    end
    if not names[name] then
        names[name] = match.objectiveText or true
        ns.Debug("Gelernt: " .. name .. " -> " .. tostring(match.objectiveText))
    end
end

local function LearnedMatch(name)
    if not ns.db then
        return nil
    end
    for questID, byQuest in pairs(ns.db.learned) do
        if type(byQuest) == "table" then
            for key, names in pairs(byQuest) do
                if type(names) == "table" and names[name] then
                    local text = type(names[name]) == "string" and names[name] or nil
                    local candidate = {
                        questID = questID,
                        objectiveKey = key,
                        objectiveText = text,
                        title = ns.quests[questID] and ns.quests[questID].title or nil,
                    }
                    if IsEntryNeeded(candidate) then
                        return candidate
                    end
                end
            end
        end
    end
    return nil
end

function ns.CountLearned()
    local count = 0
    for _, byQuest in pairs(ns.db.learned) do
        if type(byQuest) == "table" then
            for _, names in pairs(byQuest) do
                if type(names) == "table" then
                    for _ in pairs(names) do
                        count = count + 1
                    end
                end
            end
        end
    end
    return count
end

---------------------------------------------------------------------------
-- Tooltip-Scan
-- Rueckgabe: "unavailable" (keine/secret Daten), "noquest" (keine Questzeilen),
--            "done" (Questzeilen, aber nichts Offenes fuer uns), "open", match
---------------------------------------------------------------------------

local function IsLineOpen(line, text)
    local completed = line.completed
    if completed ~= nil then
        return not completed
    end
    local cur, req = line.numFulfilled, line.numRequired
    if type(cur) == "number" and type(req) == "number" and req > 0 then
        return cur < req
    end
    if text then
        local c, r = text:match("(%d+)%s*/%s*(%d+)")
        if c and r then
            return tonumber(c) < tonumber(r)
        end
    end
    return true
end

local function ScanTooltip(unit)
    if not (C_TooltipInfo and C_TooltipInfo.GetUnit) then
        return "unavailable"
    end
    local ok, data = pcall(C_TooltipInfo.GetUnit, unit)
    if not ok or type(data) ~= "table" or type(data.lines) ~= "table" then
        return "unavailable"
    end

    local sawQuest = false
    local currentQuestID = nil   -- nil = keine Ueberschrift, false = fremde Quest
    local currentTitle = nil
    local otherPlayer = false

    for _, line in ipairs(data.lines) do
        local lt = line.type
        if ns.IsSecret(lt) then
            return "unavailable"
        end
        if lt == LINE_QUEST_PLAYER then
            if ns.IsSecret(line.leftText) then
                return "unavailable"
            end
            otherPlayer = not ns.IsOwnName(ns.SafeString(line.leftText))
        elseif lt == LINE_QUEST_TITLE then
            sawQuest = true
            otherPlayer = false
            if ns.IsSecret(line.id) or ns.IsSecret(line.leftText) then
                return "unavailable"
            end
            currentTitle = ns.SafeString(line.leftText)
            local id = line.id
            if type(id) == "number" and id > 0 then
                currentQuestID = id
            elseif currentTitle and ns.questIDByTitle[currentTitle] then
                currentQuestID = ns.questIDByTitle[currentTitle]
            else
                currentQuestID = false
            end
            if currentQuestID and not QuestInLog(currentQuestID) then
                currentQuestID = false
            end
        elseif lt == LINE_QUEST_OBJECTIVE then
            sawQuest = true
            if ns.IsSecret(line.leftText) or ns.IsSecret(line.completed)
                or ns.IsSecret(line.numFulfilled) or ns.IsSecret(line.numRequired) then
                return "unavailable"
            end
            if not otherPlayer and currentQuestID ~= false then
                local text = ns.SafeString(line.leftText)
                if text and IsLineOpen(line, text) then
                    local candidate = {
                        questID = currentQuestID,
                        title = currentTitle,
                        objectiveKey = ns.ObjectiveKey(text),
                        objectiveText = CleanObjectiveText(text),
                    }
                    if IsEntryNeeded(candidate) then
                        return "open", candidate
                    end
                end
            end
        end
    end

    return sawQuest and "done" or "noquest"
end

---------------------------------------------------------------------------
-- Einheiten pruefen
---------------------------------------------------------------------------

local function AddOrUpdate(name, unit, match, now)
    local existing = ns.trackedMobs[name]
    local creatureID = ExtractCreatureID(unit)
    if not existing then
        ns.trackedMobs[name] = {
            name = name,
            creatureID = creatureID,
            questTitle = match.title,
            questID = match.questID,
            objectiveKey = match.objectiveKey,
            objectiveText = match.objectiveText,
            firstSeen = now,
            lastSeen = now,
        }
        ns.Debug("Questmob hinzugefuegt: " .. name .. " (" .. tostring(match.objectiveText) .. ")")
        ns.RequestBarUpdate()
    else
        existing.lastSeen = now
        existing.creatureID = existing.creatureID or creatureID
        existing.questTitle = match.title or existing.questTitle
        existing.questID = match.questID or existing.questID
        existing.objectiveKey = match.objectiveKey or existing.objectiveKey
        existing.objectiveText = match.objectiveText or existing.objectiveText
    end
end

function ns.InspectUnit(unit, force)
    if not ns.db or not ns.db.enabled then
        return
    end
    if not ns.IsAttackableNPC(unit) then
        return
    end
    local name = ns.SafeUnitName(unit)
    if not name or name == "" then
        return
    end

    local now = GetTime()
    local existing = ns.trackedMobs[name]
    if existing then
        existing.lastSeen = now
        if not existing.creatureID then
            existing.creatureID = ExtractCreatureID(unit)
        end
        if existing.isTest or existing.isManual then
            return
        end
    end
    if not existing and dismissedUntil[name] and now < dismissedUntil[name] then
        return
    end
    if not force and not existing and negativeCache[name] and (now - negativeCache[name]) < NEGATIVE_TTL then
        return
    end

    local status, match = ScanTooltip(unit)
    if status == "open" then
        Learn(match, name)
    elseif status == "unavailable" or status == "noquest" then
        -- Tooltip im Kampf "secret" oder Questdaten noch nicht geladen: gelernte Zuordnung nutzen
        match = LearnedMatch(name)
        if match then
            status = "open"
        end
    end

    if status == "open" then
        negativeCache[name] = nil
        AddOrUpdate(name, unit, match, now)
    elseif status == "done" then
        negativeCache[name] = now
        if existing then
            ns.Debug("Tooltip zeigt kein offenes Ziel mehr, entferne: " .. name)
            ns.trackedMobs[name] = nil
            ns.RequestBarUpdate()
        end
    elseif status == "noquest" then
        -- NICHT entfernen: Questzeilen laden manchmal verzoegert. Entfernen uebernehmen Questlog + Timeout.
        negativeCache[name] = now
    end
end

-- Alle Namensplaketten-Einheiten. Zwei Wege, weil Ersatz-Plaketten (z. B. von anderen Addons)
-- das Feld namePlateUnitToken nicht immer setzen: zusaetzlich nameplate1..40 direkt abfragen.
local MAX_NAMEPLATES = 40
local function ForEachNameplateUnit(fn)
    local seen = {}
    if C_NamePlate and C_NamePlate.GetNamePlates then
        local ok, plates = pcall(C_NamePlate.GetNamePlates)
        if ok and type(plates) == "table" then
            for _, plate in ipairs(plates) do
                local unit = plate.namePlateUnitToken or (plate.UnitFrame and plate.UnitFrame.unit)
                if type(unit) == "string" and not ns.IsSecret(unit) and not seen[unit] then
                    seen[unit] = true
                    fn(unit)
                end
            end
        end
    end
    for i = 1, MAX_NAMEPLATES do
        local unit = "nameplate" .. i
        if not seen[unit] and ns.SafeBool(UnitExists, unit) == true then
            seen[unit] = true
            fn(unit)
        end
    end
end
ns.ForEachNameplateUnit = ForEachNameplateUnit

function ns.RefreshVisibleUnits()
    if not ns.db or not ns.db.enabled then
        return
    end
    ForEachNameplateUnit(function(unit)
        ns.InspectUnit(unit)
    end)
    ns.InspectUnit("target")
    ns.InspectUnit("mouseover")
    ns.InspectUnit("focus")
    if ns.RefreshPortraits then
        ns.RefreshPortraits()
    end
end

-- Sucht eine sichtbare Einheit mit diesem Namen (fuer Portraits und Marker-Anzeige)
function ns.FindVisibleUnitByName(name)
    local found
    local function Check(unit)
        if not found and ns.SafeBool(UnitExists, unit) == true and ns.SafeUnitName(unit) == name then
            found = unit
        end
    end
    Check("target")
    Check("mouseover")
    ForEachNameplateUnit(Check)
    return found
end

function ns.PruneTimedOutMobs()
    if not ns.db then
        return
    end
    local timeout = ns.db.timeoutSeconds or 300
    if timeout <= 0 then
        return -- 0 = nie automatisch entfernen
    end
    local now = GetTime()
    local changed = false
    for name, entry in pairs(ns.trackedMobs) do
        if not entry.isTest and not entry.isManual and (now - (entry.lastSeen or 0)) > timeout then
            ns.Debug("Timeout (" .. timeout .. "s), entferne: " .. name)
            ns.trackedMobs[name] = nil
            changed = true
        end
    end
    if changed then
        ns.RequestBarUpdate()
    end
end

function ns.DismissMob(mobName)
    if mobName and ns.trackedMobs[mobName] then
        ns.trackedMobs[mobName] = nil
        dismissedUntil[mobName] = GetTime() + 120 -- nicht sofort wieder einsammeln
        ns.RequestBarUpdate()
    end
end

---------------------------------------------------------------------------
-- Manuell hinzufuegen (/aqtm add)
-- Manuelle Eintraege bleiben, bis man sie per Rechtsklick entfernt.
---------------------------------------------------------------------------

-- 'Kobold Wolf' -> 2 Namen; Namen mit Leerzeichen in "..." oder mit Komma trennen
local function ParseNameList(text)
    local names = {}
    text = text or ""
    if text:find(",", 1, true) then
        for part in text:gmatch("[^,]+") do
            local name = part:gsub('"', ""):match("^%s*(.-)%s*$")
            if name ~= "" then
                table.insert(names, name)
            end
        end
        return names
    end
    local i, len = 1, #text
    while i <= len do
        local c = text:sub(i, i)
        if c:match("%s") then
            i = i + 1
        elseif c == '"' then
            local close = text:find('"', i + 1, true) or (len + 1)
            local name = text:sub(i + 1, close - 1):match("^%s*(.-)%s*$")
            if name ~= "" then
                table.insert(names, name)
            end
            i = close + 1
        else
            local stop = text:find('[%s"]', i) or (len + 1)
            table.insert(names, text:sub(i, stop - 1))
            i = stop
        end
    end
    return names
end

-- Gross-/Kleinschreibung an einen sichtbaren Mob anpassen (/targetexact braucht den genauen Namen)
local function ResolveVisibleName(typed)
    local lower = typed:lower()
    local foundName, foundUnit
    local function Check(unit)
        if foundName then
            return
        end
        local name = ns.SafeUnitName(unit)
        if name and name:lower() == lower then
            foundName, foundUnit = name, unit
        end
    end
    Check("target")
    Check("mouseover")
    Check("focus")
    ForEachNameplateUnit(Check)
    return foundName, foundUnit
end

local function AddManual(name, unit)
    local now = GetTime()
    dismissedUntil[name] = nil
    negativeCache[name] = nil
    local existing = ns.trackedMobs[name]
    if existing then
        existing.lastSeen = now
        return false
    end
    ns.trackedMobs[name] = {
        name = name,
        creatureID = unit and ExtractCreatureID(unit) or nil,
        questTitle = ns.L.MANUAL_TITLE,
        firstSeen = now,
        lastSeen = now,
        isManual = true,
    }
    ns.Debug("Manuell hinzugefuegt: " .. name)
    return true
end

-- Ohne Namen: aktuelles Ziel (muss ein angreifbarer NPC sein)
function ns.AddToBar(text)
    local names = ParseNameList(text)
    if #names == 0 then
        local name = ns.IsAttackableNPC("target") and ns.SafeUnitName("target") or nil
        if not name or name == "" then
            ns.Print(ns.L.MSG_ADD_NO_TARGET)
            return
        end
        names = { name }
    end
    local added, already = {}, {}
    for _, typed in ipairs(names) do
        local name, unit = ResolveVisibleName(typed)
        name = name or typed
        if AddManual(name, unit) then
            table.insert(added, name)
        else
            table.insert(already, name)
        end
    end
    if #added > 0 then
        ns.Print(string.format(ns.L.MSG_ADDED, table.concat(added, ", ")))
        if InCombatLockdown() then
            ns.Print(ns.L.MSG_ADD_COMBAT)
        end
        ns.RequestBarUpdate()
    end
    if #already > 0 then
        ns.Print(string.format(ns.L.MSG_ADD_ALREADY, table.concat(already, ", ")))
    end
end

---------------------------------------------------------------------------
-- Raid-Marker
---------------------------------------------------------------------------

function ns.GetUsedRaidMarkers()
    local used = {}
    local function Record(unit)
        local idx = ns.ReadRaidMarker(unit)
        if idx then
            used[idx] = true
        end
    end
    Record("target")
    Record("focus")
    Record("mouseover")
    ForEachNameplateUnit(Record)
    if IsInRaid and IsInRaid() then
        for i = 1, 40 do
            Record("raid" .. i .. "target")
        end
    elseif IsInGroup and IsInGroup() then
        for i = 1, 4 do
            Record("party" .. i .. "target")
        end
    end
    return used
end

function ns.AdvanceRaidMarkerRotation()
    nextMarkerIndex = nextMarkerIndex - 1
    if nextMarkerIndex < 1 then
        nextMarkerIndex = 8
    end
end

function ns.GetNextRaidMarker()
    if not ns.db then
        return 8
    end
    local used = ns.GetUsedRaidMarkers()
    local start = ns.db.rotateMarkers and nextMarkerIndex or (ns.db.raidMarker or 8)
    for offset = 0, 7 do
        local candidate = ((start - 1 - offset) % 8) + 1
        if not used[candidate] then
            return candidate
        end
    end
    return nil
end

-- Fuer den Makro-Modus: sind alle sichtbaren Mobs dieses Namens schon markiert?
function ns.IsMobAlreadyMarked(mobName)
    local total, marked = 0, 0
    local function Check(unit)
        if ns.IsAttackableNPC(unit) and ns.SafeUnitName(unit) == mobName then
            total = total + 1
            if ns.UnitHasRaidMarker(unit) then
                marked = marked + 1
            end
        end
    end
    ForEachNameplateUnit(Check)
    Check("mouseover")
    return total > 0 and marked == total
end

---------------------------------------------------------------------------
-- Testmodus
---------------------------------------------------------------------------

local function CollectNearbyTestMobs(limit)
    local found, seen = {}, {}
    local candidates = { "target", "mouseover" }
    ForEachNameplateUnit(function(unit)
        table.insert(candidates, unit)
    end)
    for _, unit in ipairs(candidates) do
        if #found >= limit then
            break
        end
        if ns.SafeBool(UnitExists, unit) == true and ns.SafeBool(UnitIsPlayer, unit) == false
            and ns.SafeBool(UnitIsDeadOrGhost, unit) == false then
            local name = ns.SafeUnitName(unit)
            if name and name ~= "" and not seen[name] and not ns.trackedMobs[name] then
                seen[name] = true
                table.insert(found, { name = name, creatureID = ExtractCreatureID(unit) })
            end
        end
    end
    return found
end

function ns.ToggleTestMode()
    ns.testMode = not ns.testMode
    if ns.testMode then
        local nearby = CollectNearbyTestMobs(2)
        local now = GetTime()
        if #nearby > 0 then
            for i, mob in ipairs(nearby) do
                ns.trackedMobs[mob.name] = {
                    name = mob.name,
                    creatureID = mob.creatureID,
                    questTitle = ns.L.TEST_QUEST_TITLE,
                    objectiveText = ns.L.TEST_OBJECTIVE .. " (" .. i .. ")",
                    firstSeen = now + (i * 0.01),
                    lastSeen = now,
                    isTest = true,
                }
            end
            ns.Print(string.format(ns.L.MSG_TEST_ON_NEARBY, #nearby))
        else
            ns.trackedMobs["Test Kobold"] = {
                name = "Test Kobold", creatureID = 10902,
                questTitle = ns.L.TEST_QUEST_TITLE, objectiveText = ns.L.TEST_OBJECTIVE .. ": 0/5",
                firstSeen = now, lastSeen = now, isTest = true,
            }
            ns.trackedMobs["Test Wolf"] = {
                name = "Test Wolf", creatureID = 299,
                questTitle = ns.L.TEST_QUEST_TITLE, objectiveText = ns.L.TEST_OBJECTIVE .. ": 2/6",
                firstSeen = now + 0.01, lastSeen = now, isTest = true,
            }
            ns.Print(ns.L.MSG_TEST_ON_FALLBACK)
        end
    else
        for name, entry in pairs(ns.trackedMobs) do
            if entry.isTest then
                ns.trackedMobs[name] = nil
            end
        end
        ns.Print(ns.L.MSG_TEST_OFF)
    end
    ns.RequestBarUpdate()
end

---------------------------------------------------------------------------
-- Diagnose
---------------------------------------------------------------------------

function ns.RunApiCheck()
    local function yn(v)
        return v and "|cff00ff00ja|r" or "|cffff4444nein|r"
    end
    ns.Print("=== API-Check (Interface " .. tostring(select(4, GetBuildInfo())) .. ") ===")
    ns.Print("Locale: " .. tostring(GetLocale and GetLocale() or "?") .. " (aktiv: " .. ns.GetActiveLocale() .. ")")
    ns.Print("C_TooltipInfo.GetUnit: " .. yn(C_TooltipInfo and C_TooltipInfo.GetUnit))
    ns.Print("C_QuestLog.GetInfo: " .. yn(C_QuestLog and C_QuestLog.GetInfo))
    ns.Print("C_NamePlate.GetNamePlates: " .. yn(C_NamePlate and C_NamePlate.GetNamePlates))
    ns.Print("Feindliche Namensplaketten an: " .. yn(GetCVarBool and GetCVarBool("nameplateShowEnemies")))
    ns.Print("Ping-System: " .. yn(ns.PingAvailable()))
    ns.Print("Marker: /tm im Makro-Button (kein SetRaidTarget)")
    ns.Print("Secret Values aktiv: " .. yn(type(issecretvalue) == "function"))
    ns.Print("Spielername: " .. tostring(playerName) .. " / Nachname: " .. tostring(playerSurname))
    local n = 0
    for _ in pairs(ns.quests) do
        n = n + 1
    end
    ns.Print("Quests im Log gelesen: " .. n .. "  Gelernte Zuordnungen: " .. ns.CountLearned())
end

-- /aqtm scan: zeigt die Tooltip-Zeilen von Ziel/Mouseover - hilft beim Fehlersuchen im Spiel
function ns.DumpNearby()
    local total, attackable = 0, 0
    ns.Print("=== Mobs in der Naehe ===")
    ns.Print("Feindliche Namensplaketten an: " .. tostring(GetCVarBool and GetCVarBool("nameplateShowEnemies")))
    ForEachNameplateUnit(function(unit)
        total = total + 1
        if ns.IsAttackableNPC(unit) then
            attackable = attackable + 1
            local name = ns.SafeUnitName(unit)
            local status, match = ScanTooltip(unit)
            local tracked = name and ns.trackedMobs[name] and " [Leiste]" or ""
            ns.Print(string.format("%s: %s -> %s%s%s", unit, tostring(name or "<secret>"), status,
                (match and (" (" .. tostring(match.objectiveText) .. ")") or ""), tracked))
        end
    end)
    ns.Print(string.format("Plaketten: %d, angreifbare NPCs: %d", total, attackable))
    if total == 0 then
        ns.Print("Keine Plaketten gefunden: Taste V (feindliche Namensplaketten) einschalten.")
    end
end

function ns.DumpTooltip()
    local unit = ns.SafeBool(UnitExists, "target") and "target" or "mouseover"
    if ns.SafeBool(UnitExists, unit) ~= true then
        ns.Print(ns.L.MSG_SCAN_NO_UNIT)
        return
    end
    ns.Print("Tooltip von " .. unit .. ": " .. tostring(ns.SafeUnitName(unit) or "<secret>"))
    if not (C_TooltipInfo and C_TooltipInfo.GetUnit) then
        ns.Print("C_TooltipInfo.GetUnit fehlt")
        return
    end
    local ok, data = pcall(C_TooltipInfo.GetUnit, unit)
    if not ok or type(data) ~= "table" or type(data.lines) ~= "table" then
        ns.Print("Keine Tooltip-Daten (" .. tostring(data) .. ")")
        return
    end
    for i, line in ipairs(data.lines) do
        local function show(v)
            if ns.IsSecret(v) then
                return "<secret>"
            end
            return tostring(v)
        end
        ns.Print(string.format("%d: type=%s id=%s completed=%s text=%s", i,
            show(line.type), show(line.id), show(line.completed), show(line.leftText)))
    end
    local status, match = ScanTooltip(unit)
    ns.Print("Ergebnis: " .. status .. (match and (" -> " .. tostring(match.objectiveText)) or ""))
end

-- Ohne feindliche Namensplaketten sieht das Addon nur Ziel/Mouseover/Fokus -> viele Mobs fehlen.
local platesHintShown = false
function ns.CheckNameplates()
    if not GetCVarBool or not ns.db then
        return
    end
    if GetCVarBool("nameplateShowEnemies") then
        ns.platesCheckPending = false
        return
    end
    if ns.db.autoEnablePlates then
        if InCombatLockdown() then
            ns.platesCheckPending = true -- CVar nur ausserhalb des Kampfes setzen
            return
        end
        ns.platesCheckPending = false
        if pcall(SetCVar, "nameplateShowEnemies", "1") then
            ns.Print(ns.L.MSG_PLATES_ENABLED)
        end
    elseif not platesHintShown then
        platesHintShown = true
        ns.Print(ns.L.MSG_PLATES_OFF)
    end
end

function ns.ForgetLearned()
    wipe(ns.db.learned)
    ns.Print(ns.L.MSG_FORGOT)
end

---------------------------------------------------------------------------
-- Events
---------------------------------------------------------------------------

local eventFrame = CreateFrame("Frame")
local events = {
    "ADDON_LOADED",
    "PLAYER_ENTERING_WORLD",
    "NAME_PLATE_UNIT_ADDED",
    "UPDATE_MOUSEOVER_UNIT",
    "PLAYER_TARGET_CHANGED",
    "UNIT_TARGET",
    "QUEST_LOG_UPDATE",
    "UNIT_QUEST_LOG_CHANGED",
    "QUEST_REMOVED",
    "PLAYER_REGEN_ENABLED",
    "RAID_TARGET_UPDATE",
    "ADDON_ACTION_BLOCKED",
    "ADDON_ACTION_FORBIDDEN",
}
-- In Forever bricht ein unbekanntes Event die ganze Datei ab -> einzeln absichern
for _, ev in ipairs(events) do
    local ok = pcall(eventFrame.RegisterEvent, eventFrame, ev)
    if not ok then
        ns.missingEvents = (ns.missingEvents or "") .. ev .. " "
    end
end

local tickerStarted = false
local questRefreshPending = false

local function ScheduleQuestRefresh()
    if questRefreshPending then
        return
    end
    questRefreshPending = true
    C_Timer.After(0.2, function()
        questRefreshPending = false
        ns.RefreshQuestLog()
        ns.PruneCompletedQuests()
        -- Neue/geaenderte Quests: bisher "uninteressante" Mobs sofort neu pruefen
        wipe(negativeCache)
    end)
end

eventFrame:SetScript("OnEvent", function(_, event, arg1, arg2)
    if event == "ADDON_LOADED" then
        if arg1 == addonName then
            ns.InitDB()
            UpdatePlayerName()
            ns.InitUI()
            ns.InitSettings()
            if ns.missingEvents then
                ns.Debug("Events fehlen im Client: " .. ns.missingEvents)
            end
            if not tickerStarted then
                tickerStarted = true
                C_Timer.NewTicker(1.0, function()
                    ns.RefreshVisibleUnits()
                    ns.PruneTimedOutMobs()
                end)
            end
        end
    elseif event == "PLAYER_ENTERING_WORLD" then
        UpdatePlayerName()
        ns.RefreshQuestLog()
        ns.PruneCompletedQuests()
        ns.RefreshVisibleUnits()
        ns.RequestBarUpdate()
        C_Timer.After(3, ns.CheckNameplates)
    elseif event == "NAME_PLATE_UNIT_ADDED" then
        -- Einheit ist beim Event manchmal noch nicht befuellt -> kurz warten
        local unit = arg1
        C_Timer.After(0.1, function()
            ns.InspectUnit(unit)
        end)
    elseif event == "UPDATE_MOUSEOVER_UNIT" then
        ns.InspectUnit("mouseover", true)
    elseif event == "PLAYER_TARGET_CHANGED" then
        ns.InspectUnit("target", true)
        ns.UpdateTargetHighlights()
    elseif event == "UNIT_TARGET" then
        if type(arg1) == "string" and arg1:match("^party%d$") then
            ns.InspectUnit(arg1 .. "target")
        end
    elseif event == "QUEST_LOG_UPDATE" or event == "QUEST_REMOVED"
        or (event == "UNIT_QUEST_LOG_CHANGED" and arg1 == "player") then
        ScheduleQuestRefresh()
    elseif event == "PLAYER_REGEN_ENABLED" then
        -- Im Kampf waren Tooltips evtl. "secret": alles Sichtbare sofort neu pruefen
        wipe(negativeCache)
        ns.RefreshVisibleUnits()
        ns.pendingBarUpdate = false
        ns.UpdateBar()
        if ns.platesCheckPending then
            ns.CheckNameplates()
        end
    elseif event == "RAID_TARGET_UPDATE" then
        ns.UpdateTargetHighlights()
        ns.RefreshButtonMacros()
    elseif event == "ADDON_ACTION_BLOCKED" or event == "ADDON_ACTION_FORBIDDEN" then
        if arg1 == addonName then
            -- Immer melden, welche Funktion Blizzard gesperrt hat (hilft bei der Fehlersuche)
            ns.Print(string.format(ns.L.MSG_ACTION_BLOCKED, tostring(arg2)))
        end
    end
end)
