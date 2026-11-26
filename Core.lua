local addonName, ns = ...

ns.trackedMobs = {}
ns.questState = {
    byTitle = {},
    byID = {},
}
ns.testMode = false

local playerName = UnitName("player")
local scanTooltip
local nextMarkerIndex = 8

local function GetScanTooltip()
    if not scanTooltip then
        scanTooltip = CreateFrame("GameTooltip", "AutoQuestTargetMacroScanTooltip", nil, "GameTooltipTemplate")
        scanTooltip:SetOwner(WorldFrame, "ANCHOR_NONE")
    end
    return scanTooltip
end

local function NormalizeObjectiveText(text)
    if not text then
        return nil
    end
    local s = text
    s = s:gsub("^%s*[-*]%s*", "")
    s = s:gsub("%d+%s*/%s*%d+", "")
    s = s:gsub("[:%s]+$", "")
    s = s:gsub("^%s+", "")
    s = s:gsub("%s+", " ")
    s = s:lower()
    if s == "" then
        return nil
    end
    return s
end

local function ExtractCreatureID(guid)
    local safeGuid = ns.SafeString(guid)
    if not safeGuid then
        return nil
    end
    local unitType, _, _, _, _, npcID = strsplit("-", safeGuid)
    if unitType == "Creature" or unitType == "Vehicle" then
        return tonumber(npcID)
    end
    return nil
end

local function ParseProgress(text)
    if not text then
        return nil, nil
    end
    local cur, req = text:match("(%d+)%s*/%s*(%d+)")
    if cur and req then
        return tonumber(cur), tonumber(req)
    end
    return nil, nil
end

function ns.RefreshQuestLog()
    local byTitle = {}
    local byID = {}

    if C_QuestLog and C_QuestLog.GetNumQuestLogEntries and C_QuestLog.GetInfo then
        local numEntries = C_QuestLog.GetNumQuestLogEntries()
        for i = 1, numEntries do
            local info = C_QuestLog.GetInfo(i)
            if info and not info.isHeader and info.questID and info.questID > 0 then
                local title = ns.SafeString(info.title)
                local isComplete = C_QuestLog.IsComplete and C_QuestLog.IsComplete(info.questID) or false
                local objectives = {}

                if C_QuestLog.GetQuestObjectives then
                    local objs = C_QuestLog.GetQuestObjectives(info.questID)
                    if objs then
                        for _, obj in ipairs(objs) do
                            local norm = NormalizeObjectiveText(ns.SafeString(obj.text))
                            if norm then
                                objectives[norm] = obj.finished and true or false
                            end
                        end
                    end
                end

                local entry = {
                    questID = info.questID,
                    title = title,
                    isComplete = isComplete,
                    objectives = objectives,
                }
                byID[info.questID] = entry
                if title then
                    byTitle[title] = entry
                end
            end
        end
    elseif GetNumQuestLogEntries and GetQuestLogTitle then
        local numEntries = GetNumQuestLogEntries()
        for i = 1, numEntries do
            local title, _, _, isHeader, _, isComplete, _, questID = GetQuestLogTitle(i)
            if title and not isHeader then
                local safeTitle = ns.SafeString(title)
                local objectives = {}
                if GetNumQuestLeaderBoards and GetQuestLogLeaderBoard then
                    local numObj = GetNumQuestLeaderBoards(i) or 0
                    for j = 1, numObj do
                        local desc, _, finished = GetQuestLogLeaderBoard(j, i)
                        local norm = NormalizeObjectiveText(ns.SafeString(desc))
                        if norm then
                            objectives[norm] = finished and true or false
                        end
                    end
                end
                local entry = {
                    questID = questID,
                    title = safeTitle,
                    isComplete = isComplete == 1 or isComplete == true,
                    objectives = objectives,
                }
                if questID and questID > 0 then
                    byID[questID] = entry
                end
                if safeTitle then
                    byTitle[safeTitle] = entry
                end
            end
        end
    end

    ns.questState.byTitle = byTitle
    ns.questState.byID = byID
end

local function IsTrackedEntryStillNeeded(entry)
    if entry.isTest then
        return true
    end

    local qEntry
    if entry.questID and ns.questState.byID[entry.questID] then
        qEntry = ns.questState.byID[entry.questID]
    elseif entry.questTitle and ns.questState.byTitle[entry.questTitle] then
        qEntry = ns.questState.byTitle[entry.questTitle]
    end

    if (entry.questID or entry.questTitle) and not qEntry then
        return false
    end
    if qEntry then
        if qEntry.isComplete then
            return false
        end
        if entry.objectiveKey and qEntry.objectives[entry.objectiveKey] ~= nil then
            if qEntry.objectives[entry.objectiveKey] == true then
                return false
            end
        end
    end

    return true
end

function ns.PruneCompletedQuests()
    local changed = false
    for name, entry in pairs(ns.trackedMobs) do
        if not IsTrackedEntryStillNeeded(entry) then
            ns.Debug("Quest/Objective completed, removing: " .. name)
            ns.trackedMobs[name] = nil
            changed = true
        end
    end
    if changed and ns.RequestBarUpdate then
        ns.RequestBarUpdate()
    end
end

local function ScanUnitTooltipForQuest(unit)
    local linesData = {}

    if C_TooltipInfo and C_TooltipInfo.GetUnit then
        local data = C_TooltipInfo.GetUnit(unit)
        if data and data.lines then
            if TooltipUtil and TooltipUtil.SurfaceArgs then
                TooltipUtil.SurfaceArgs(data)
            end
            for _, line in ipairs(data.lines) do
                if TooltipUtil and TooltipUtil.SurfaceArgs then
                    TooltipUtil.SurfaceArgs(line)
                end
                local text = ns.SafeString(line.leftText)
                if text then
                    table.insert(linesData, {
                        type = line.type,
                        text = text,
                        completed = line.completed,
                    })
                end
            end
        end
    else
        local tt = GetScanTooltip()
        tt:ClearLines()
        tt:SetUnit(unit)
        local numLines = tt:NumLines() or 0
        for i = 1, numLines do
            local fs = _G["AutoQuestTargetMacroScanTooltipTextLeft" .. i]
            local text = fs and ns.SafeString(fs:GetText())
            if text then
                table.insert(linesData, {
                    type = nil,
                    text = text,
                    completed = nil,
                })
            end
        end
    end

    local qtType = Enum and Enum.TooltipDataLineType and Enum.TooltipDataLineType.QuestTitle
    local qoType = Enum and Enum.TooltipDataLineType and Enum.TooltipDataLineType.QuestObjective
    local qpType = Enum and Enum.TooltipDataLineType and Enum.TooltipDataLineType.QuestPlayer

    local currentQuestTitle = nil
    local currentQuestID = nil
    local belongsToOtherPlayer = false

    for _, line in ipairs(linesData) do
        local text = line.text

        if qpType and line.type == qpType then
            if playerName and text ~= playerName then
                belongsToOtherPlayer = true
            else
                belongsToOtherPlayer = false
            end
        elseif qtType and line.type == qtType then
            currentQuestTitle = text
            local qEntry = ns.questState.byTitle[text]
            currentQuestID = qEntry and qEntry.questID or nil
            belongsToOtherPlayer = false
        elseif ns.questState.byTitle[text] then
            currentQuestTitle = text
            currentQuestID = ns.questState.byTitle[text].questID
            belongsToOtherPlayer = false
        elseif not belongsToOtherPlayer then
            local cur, req = ParseProgress(text)
            local isQuestObjectiveLine = (qoType and line.type == qoType) or (cur ~= nil and req ~= nil)

            if isQuestObjectiveLine then
                local incomplete = false
                if cur and req then
                    incomplete = cur < req
                elseif line.completed ~= nil then
                    incomplete = not line.completed
                end

                if incomplete then
                    local objKey = NormalizeObjectiveText(text)
                    local candidate = {
                        questTitle = currentQuestTitle,
                        questID = currentQuestID,
                        objectiveKey = objKey,
                        objectiveText = text,
                    }
                    if IsTrackedEntryStillNeeded(candidate) then
                        return candidate
                    end
                end
            end
        end
    end

    return nil
end

function ns.InspectUnit(unit)
    if not ns.db or not ns.db.enabled then
        return
    end
    if not unit or not UnitExists(unit) then
        return
    end
    if UnitIsPlayer(unit) then
        return
    end
    if UnitIsDeadOrGhost(unit) then
        return
    end
    if not UnitCanAttack("player", unit) then
        return
    end

    local name = ns.SafeString(UnitName(unit))
    if not name or name == "" then
        return
    end

    local now = GetTime()
    local existing = ns.trackedMobs[name]
    local questMatch = ScanUnitTooltipForQuest(unit)

    if questMatch then
        local creatureID = ExtractCreatureID(UnitGUID(unit))
        if not existing then
            ns.trackedMobs[name] = {
                name = name,
                creatureID = creatureID,
                questTitle = questMatch.questTitle,
                questID = questMatch.questID,
                objectiveKey = questMatch.objectiveKey,
                objectiveText = questMatch.objectiveText,
                firstSeen = now,
                lastSeen = now,
            }
            ns.Debug("Questmob added: " .. name .. " (" .. (questMatch.objectiveText or "?") .. ")")
            if ns.RequestBarUpdate then
                ns.RequestBarUpdate()
            end
        else
            existing.lastSeen = now
            if creatureID and not existing.creatureID then
                existing.creatureID = creatureID
            end
            existing.questTitle = questMatch.questTitle or existing.questTitle
            existing.questID = questMatch.questID or existing.questID
            existing.objectiveKey = questMatch.objectiveKey or existing.objectiveKey
            existing.objectiveText = questMatch.objectiveText or existing.objectiveText
        end
    elseif existing and not existing.isTest then
        ns.Debug("Tooltip no longer shows open objective, removing: " .. name)
        ns.trackedMobs[name] = nil
        if ns.RequestBarUpdate then
            ns.RequestBarUpdate()
        end
    end
end

function ns.RefreshVisibleUnits()
    if not ns.db or not ns.db.enabled then
        return
    end

    local now = GetTime()

    if C_NamePlate and C_NamePlate.GetNamePlates then
        local plates = C_NamePlate.GetNamePlates()
        if plates then
            for _, plate in ipairs(plates) do
                local unit = plate.namePlateUnitToken
                if unit and UnitExists(unit) and not UnitIsDeadOrGhost(unit) then
                    local name = ns.SafeString(UnitName(unit))
                    if name and ns.trackedMobs[name] then
                        ns.trackedMobs[name].lastSeen = now
                        if not ns.trackedMobs[name].creatureID then
                            ns.trackedMobs[name].creatureID = ExtractCreatureID(UnitGUID(unit))
                        end
                    else
                        ns.InspectUnit(unit)
                    end
                end
            end
        end
    end

    for _, unit in ipairs({ "target", "mouseover" }) do
        if UnitExists(unit) and not UnitIsDeadOrGhost(unit) then
            local name = ns.SafeString(UnitName(unit))
            if name and ns.trackedMobs[name] then
                ns.trackedMobs[name].lastSeen = now
            end
        end
    end
end

function ns.PruneTimedOutMobs()
    if not ns.db then
        return
    end
    local timeout = ns.db.timeoutSeconds or 60
    local now = GetTime()
    local changed = false

    for name, entry in pairs(ns.trackedMobs) do
        if not entry.isTest and (now - (entry.lastSeen or 0)) > timeout then
            ns.Debug("Timeout (" .. timeout .. "s), removing: " .. name)
            ns.trackedMobs[name] = nil
            changed = true
        end
    end

    if changed and ns.RequestBarUpdate then
        ns.RequestBarUpdate()
    end
end

function ns.DismissMob(mobName)
    if not mobName then
        return
    end
    if ns.trackedMobs[mobName] then
        ns.trackedMobs[mobName] = nil
        if ns.RequestBarUpdate then
            ns.RequestBarUpdate()
        end
    end
end

local function SafeGetRaidTargetIndex(unit)
    if not GetRaidTargetIndex or not unit or not UnitExists(unit) then
        return nil
    end
    local ok, idx = pcall(GetRaidTargetIndex, unit)
    if not ok or ns.IsSecret(idx) then
        return nil
    end
    if type(idx) == "number" and idx >= 1 and idx <= 8 then
        return idx
    end
    return nil
end

function ns.GetUsedRaidMarkers()
    local used = {}

    local function Record(unit)
        local idx = SafeGetRaidTargetIndex(unit)
        if idx then
            used[idx] = true
        end
    end

    Record("target")
    Record("focus")
    Record("mouseover")

    if C_NamePlate and C_NamePlate.GetNamePlates then
        local plates = C_NamePlate.GetNamePlates()
        if plates then
            for _, plate in ipairs(plates) do
                if plate.namePlateUnitToken then
                    Record(plate.namePlateUnitToken)
                end
            end
        end
    end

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

function ns.IsMobAlreadyMarked(mobName)
    if not mobName then
        return false
    end

    if UnitExists("target") and not UnitIsDeadOrGhost("target") then
        local tName = ns.SafeString(UnitName("target"))
        if tName and tName == mobName and SafeGetRaidTargetIndex("target") then
            return true
        end
    end

    local totalMatching = 0
    local markedMatching = 0

    local function CheckUnit(unit)
        if unit and UnitExists(unit) and not UnitIsDeadOrGhost(unit) then
            local uName = ns.SafeString(UnitName(unit))
            if uName and uName == mobName then
                totalMatching = totalMatching + 1
                if SafeGetRaidTargetIndex(unit) then
                    markedMatching = markedMatching + 1
                end
            end
        end
    end

    if C_NamePlate and C_NamePlate.GetNamePlates then
        local plates = C_NamePlate.GetNamePlates()
        if plates then
            for _, plate in ipairs(plates) do
                if plate.namePlateUnitToken then
                    CheckUnit(plate.namePlateUnitToken)
                end
            end
        end
    end
    CheckUnit("mouseover")
    CheckUnit("focus")

    if totalMatching > 0 and markedMatching == totalMatching then
        return true
    end

    return false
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

local function CollectNearbyTestMobs(limit)
    local found = {}
    local seenNames = {}

    local candidates = { "target", "mouseover" }
    if C_NamePlate and C_NamePlate.GetNamePlates then
        local plates = C_NamePlate.GetNamePlates()
        if plates then
            for _, plate in ipairs(plates) do
                if plate.namePlateUnitToken then
                    table.insert(candidates, plate.namePlateUnitToken)
                end
            end
        end
    end
    for i = 1, 4 do
        table.insert(candidates, "party" .. i .. "target")
    end

    local function TryAddFromPass(requireAttackable)
        for _, unit in ipairs(candidates) do
            if #found >= limit then
                return
            end
            if UnitExists(unit) and not UnitIsPlayer(unit) and not UnitIsDeadOrGhost(unit) then
                if not requireAttackable or UnitCanAttack("player", unit) then
                    local name = ns.SafeString(UnitName(unit))
                    if name and name ~= "" and not seenNames[name] and not ns.trackedMobs[name] then
                        seenNames[name] = true
                        table.insert(found, {
                            name = name,
                            creatureID = ExtractCreatureID(UnitGUID(unit)),
                        })
                    end
                end
            end
        end
    end

    TryAddFromPass(true)
    if #found < limit then
        TryAddFromPass(false)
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
                name = "Test Kobold",
                creatureID = 10902,
                questTitle = ns.L.TEST_QUEST_TITLE,
                objectiveText = ns.L.TEST_OBJECTIVE .. ": 0/5",
                firstSeen = now,
                lastSeen = now,
                isTest = true,
            }
            ns.trackedMobs["Test Wolf"] = {
                name = "Test Wolf",
                creatureID = 299,
                questTitle = ns.L.TEST_QUEST_TITLE,
                objectiveText = ns.L.TEST_OBJECTIVE .. ": 2/6",
                firstSeen = now + 0.01,
                lastSeen = now,
                isTest = true,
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
    if ns.RequestBarUpdate then
        ns.RequestBarUpdate()
    end
end

function ns.RunApiCheck()
    ns.Print("=== WoW: Forever API-Check ===")
    ns.Print("Locale: " .. tostring(GetLocale and GetLocale() or "?") .. " (active: " .. ns.GetActiveLocale() .. ")")
    ns.Print("C_TooltipInfo.GetUnit: " .. tostring(C_TooltipInfo ~= nil and C_TooltipInfo.GetUnit ~= nil))
    ns.Print("C_QuestLog.GetInfo: " .. tostring(C_QuestLog ~= nil and C_QuestLog.GetInfo ~= nil))
    ns.Print("C_NamePlate.GetNamePlates: " .. tostring(C_NamePlate ~= nil and C_NamePlate.GetNamePlates ~= nil))
    ns.Print("C_Ping: " .. tostring(C_Ping ~= nil) .. " / C_PingSecure: " .. tostring(C_PingSecure ~= nil))
    ns.Print("UnitIsTapDenied: " .. tostring(UnitIsTapDenied ~= nil))
    ns.Print("SetRaidTarget: " .. tostring(SetRaidTarget ~= nil))
    ns.Print("Settings.RegisterCanvasLayoutCategory: " .. tostring(Settings ~= nil and Settings.RegisterCanvasLayoutCategory ~= nil))
end

local eventFrame = CreateFrame("Frame")
eventFrame:RegisterEvent("ADDON_LOADED")
eventFrame:RegisterEvent("PLAYER_ENTERING_WORLD")
eventFrame:RegisterEvent("NAME_PLATE_UNIT_ADDED")
eventFrame:RegisterEvent("UPDATE_MOUSEOVER_UNIT")
eventFrame:RegisterEvent("PLAYER_TARGET_CHANGED")
eventFrame:RegisterEvent("UNIT_TARGET")
eventFrame:RegisterEvent("QUEST_LOG_UPDATE")
eventFrame:RegisterEvent("UNIT_QUEST_LOG_CHANGED")
eventFrame:RegisterEvent("PLAYER_REGEN_ENABLED")
eventFrame:RegisterEvent("RAID_TARGET_UPDATE")
eventFrame:RegisterEvent("ADDON_ACTION_BLOCKED")
eventFrame:RegisterEvent("ADDON_ACTION_FORBIDDEN")

local tickerStarted = false

eventFrame:SetScript("OnEvent", function(_, event, arg1, arg2)
    if event == "ADDON_LOADED" then
        if arg1 == addonName then
            ns.InitDB()
            ns.InitUI()
            ns.InitSettings()
            if not tickerStarted then
                tickerStarted = true
                C_Timer.NewTicker(1.0, function()
                    ns.RefreshVisibleUnits()
                    ns.PruneTimedOutMobs()
                end)
            end
        end
    elseif event == "PLAYER_ENTERING_WORLD" then
        playerName = UnitName("player")
        ns.RefreshQuestLog()
        ns.PruneCompletedQuests()
        ns.RefreshVisibleUnits()
        ns.RequestBarUpdate()
    elseif event == "NAME_PLATE_UNIT_ADDED" then
        ns.InspectUnit(arg1)
    elseif event == "UPDATE_MOUSEOVER_UNIT" then
        ns.InspectUnit("mouseover")
    elseif event == "PLAYER_TARGET_CHANGED" then
        ns.InspectUnit("target")
        if ns.UpdateTargetHighlights then
            ns.UpdateTargetHighlights()
        end
        if ns.RefreshButtonMacros then
            ns.RefreshButtonMacros()
        end
    elseif event == "UNIT_TARGET" then
        if arg1 and arg1 ~= "player" and arg1:match("^party%d+$") then
            ns.InspectUnit(arg1 .. "target")
        end
    elseif event == "QUEST_LOG_UPDATE" or (event == "UNIT_QUEST_LOG_CHANGED" and arg1 == "player") then
        ns.RefreshQuestLog()
        ns.PruneCompletedQuests()
    elseif event == "PLAYER_REGEN_ENABLED" then
        if ns.pendingBarUpdate then
            ns.pendingBarUpdate = false
            ns.UpdateBar()
        end
    elseif event == "RAID_TARGET_UPDATE" then
        if ns.RefreshButtonMacros then
            ns.RefreshButtonMacros()
        end
    elseif event == "ADDON_ACTION_BLOCKED" or event == "ADDON_ACTION_FORBIDDEN" then
        if arg1 == addonName then
            ns.Print(event .. ": " .. tostring(arg2))
        end
    end
end)
