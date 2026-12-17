local addonName, ns = ...

local MAX_POOL_BUTTONS = 12
local barFrame
local headerBar
local headerText
local buttons = {}

ns.pendingBarUpdate = false

function ns.PingAvailable()
    return (C_Ping ~= nil) or (C_PingSecure ~= nil)
end

-- Der Marker wird per /tm im sicheren Makro gesetzt. SetRaidTarget aus Addon-Code ist in
-- Forever gesperrt (Blizzard-Popup "action only available to the Blizzard UI").
-- /tm nur, wenn der Mob noch keinen Marker hat (sonst wuerde /tm ihn wieder entfernen).
local function BuildMacroText(entry)
    local safeName = (entry.name or ""):gsub("[\r\n;]", "")
    local lines = {
        "/cleartarget",
        "/targetexact " .. safeName,
    }
    if ns.db.pingEnabled and ns.PingAvailable() then
        local pingType = ns.db.pingType or "auto"
        if pingType == "auto" then
            table.insert(lines, "/ping [@target,exists,nodead,harm]")
        else
            table.insert(lines, "/ping [@target,exists,nodead,harm] " .. pingType)
        end
    end
    if ns.db.raidMarkerEnabled and not ns.IsMobAlreadyMarked(entry.name) then
        local marker = ns.GetNextRaidMarker()
        if marker then
            table.insert(lines, "/tm [@target,exists,nodead,harm] " .. marker)
        end
    end
    return table.concat(lines, "\n")
end

local function MatchesClickPhase(down)
    if down ~= nil and GetCVarBool then
        local useKeyDown = GetCVarBool("ActionButtonUseKeyDown")
        if useKeyDown ~= nil and down ~= useKeyDown then
            return false
        end
    end
    return true
end

local function SetPortrait(btn, entry)
    local model = btn.model
    if entry.creatureID then
        if btn.portraitKey ~= "c" .. entry.creatureID then
            btn.portraitKey = "c" .. entry.creatureID
            model:ClearModel()
            pcall(model.SetCreature, model, entry.creatureID)
        end
        model:Show()
        btn.fallbackIcon:SetAlpha(0.2)
        return
    end
    -- Keine lesbare GUID (secret): Modell direkt von einer sichtbaren Einheit uebernehmen
    if btn.portraitKey ~= "n" .. entry.name then
        local unit = ns.FindVisibleUnitByName(entry.name)
        if unit and pcall(model.SetUnit, model, unit) then
            btn.portraitKey = "n" .. entry.name
            model:Show()
            btn.fallbackIcon:SetAlpha(0.2)
            return
        end
        btn.portraitKey = nil
        model:ClearModel()
        model:Hide()
        btn.fallbackIcon:SetAlpha(0.85)
    end
end

local function CreateMobButton(index)
    local btn = CreateFrame("Button", "AutoQuestTargetMarkButton" .. index, barFrame, "SecureActionButtonTemplate")
    btn:RegisterForClicks("AnyUp", "AnyDown")
    btn:SetAttribute("type1", "macro")
    btn:SetAttribute("macrotext1", "")
    -- Mit gedrueckter Shift-Taste macht der Linksklick nichts: Shift+Ziehen verschiebt nur die Leiste
    btn:SetAttribute("shift-type1", "macro")
    btn:SetAttribute("shift-macrotext1", "")
    btn:RegisterForDrag("LeftButton")
    btn:SetScript("OnDragStart", function()
        if IsShiftKeyDown() then
            GameTooltip:Hide()
            ns.StartBarMove(true)
        end
    end)
    btn:SetScript("OnDragStop", function()
        ns.StopBarMove()
    end)

    local bg = btn:CreateTexture(nil, "BACKGROUND")
    bg:SetAllPoints()
    bg:SetColorTexture(0.08, 0.08, 0.1, 0.85)

    local fallbackIcon = btn:CreateTexture(nil, "ARTWORK")
    fallbackIcon:SetPoint("TOPLEFT", 3, -3)
    fallbackIcon:SetPoint("BOTTOMRIGHT", -3, 3)
    fallbackIcon:SetTexture("Interface\\Icons\\INV_Misc_QuestionMark")
    fallbackIcon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    fallbackIcon:SetAlpha(0.35)
    btn.fallbackIcon = fallbackIcon

    local model = CreateFrame("PlayerModel", nil, btn)
    model:EnableMouse(false)
    model:SetPoint("TOPLEFT", 3, -3)
    model:SetPoint("BOTTOMRIGHT", -3, 3)
    model:SetScript("OnModelLoaded", function(self)
        if self.SetPortraitZoom then
            self:SetPortraitZoom(0.85)
        end
        if self.SetFacing then
            self:SetFacing(0.3)
        end
    end)
    btn.model = model

    local border = CreateFrame("Frame", nil, btn, "BackdropTemplate")
    border:EnableMouse(false)
    border:SetAllPoints()
    border:SetFrameLevel(model:GetFrameLevel() + 1)
    border:SetBackdrop({
        edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
        edgeSize = 12,
    })
    border:SetBackdropBorderColor(0.35, 0.75, 1.0, 0.9)
    btn.border = border

    local highlight = btn:CreateTexture(nil, "HIGHLIGHT")
    highlight:SetAllPoints()
    highlight:SetColorTexture(1, 1, 1, 0.15)

    local nameText = border:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    nameText:SetPoint("BOTTOMLEFT", btn, "BOTTOMLEFT", 2, 2)
    nameText:SetPoint("BOTTOMRIGHT", btn, "BOTTOMRIGHT", -2, 2)
    nameText:SetJustifyH("CENTER")
    nameText:SetWordWrap(false)
    nameText:SetTextColor(1, 0.92, 0.6)
    btn.nameText = nameText

    btn:SetScript("PreClick", function(self, mouseButton, down)
        if mouseButton ~= "LeftButton" or IsShiftKeyDown() or not MatchesClickPhase(down) then
            return
        end
        if not InCombatLockdown() and self.mobName then
            local entry = ns.trackedMobs[self.mobName]
            if entry then
                self:SetAttribute("macrotext1", BuildMacroText(entry))
            end
        end
    end)

    btn:SetScript("PostClick", function(self, mouseButton, down)
        if not MatchesClickPhase(down) then
            return
        end
        if mouseButton == "LeftButton" and IsShiftKeyDown() then
            return -- Shift+Klick/Ziehen = verschieben, kein Anvisieren
        end
        ns.Debug("PostClick: " .. tostring(self.mobName) .. " (" .. tostring(mouseButton) .. ")")
        if mouseButton == "LeftButton" then
            if ns.db.raidMarkerEnabled and ns.db.rotateMarkers and self.mobName then
                ns.AdvanceRaidMarkerRotation()
                ns.RefreshButtonMacros()
            end
        elseif mouseButton == "RightButton" then
            if self.mobName then
                ns.DismissMob(self.mobName)
            end
        end
    end)

    btn:SetScript("OnEnter", function(self)
        if not self.mobName then
            return
        end
        GameTooltip:SetOwner(self, "ANCHOR_TOP")
        GameTooltip:ClearLines()
        GameTooltip:AddLine(self.mobName, 1, 0.85, 0.2)
        if self.questTitle then
            GameTooltip:AddLine(self.questTitle, 0.4, 0.85, 1)
        end
        if self.objectiveText then
            GameTooltip:AddLine(self.objectiveText, 0.9, 0.9, 0.9)
        end
        GameTooltip:AddLine(" ")
        local leftAction = ns.L.TT_LEFT_TARGET
            .. ((ns.db.pingEnabled and ns.PingAvailable()) and ns.L.TT_PLUS_PING or "")
            .. (ns.db.raidMarkerEnabled and ns.L.TT_PLUS_MARKER or "")
        GameTooltip:AddLine(leftAction, 0.7, 1, 0.7)
        GameTooltip:AddLine(ns.L.TT_RIGHT_DISMISS, 0.8, 0.6, 0.6)
        GameTooltip:AddLine(ns.L.TT_SHIFT_DRAG, 0.6, 0.8, 1)
        GameTooltip:Show()
    end)

    btn:SetScript("OnLeave", function()
        GameTooltip:Hide()
    end)

    btn:Hide()
    return btn
end

function ns.UpdateTargetHighlights()
    local targetName = ns.SafeUnitName("target")
    for _, btn in ipairs(buttons) do
        if btn:IsShown() and btn.mobName then
            if targetName and targetName == btn.mobName then
                btn.border:SetBackdropBorderColor(1.0, 0.82, 0.1, 1.0)
            else
                btn.border:SetBackdropBorderColor(0.35, 0.75, 1.0, 0.85)
            end
        end
    end
end

function ns.RefreshButtonMacros()
    if InCombatLockdown() then
        ns.pendingBarUpdate = true
        return
    end
    for _, btn in ipairs(buttons) do
        if btn:IsShown() and btn.mobName then
            local entry = ns.trackedMobs[btn.mobName]
            if entry then
                btn:SetAttribute("macrotext1", BuildMacroText(entry))
            end
        end
    end
end

function ns.RequestBarUpdate()
    if InCombatLockdown() then
        ns.pendingBarUpdate = true
        return
    end
    ns.UpdateBar()
end

local function Clamp(v, lo, hi)
    return math.max(lo, math.min(hi, v))
end

function ns.SetBarScalePercent(pct)
    ns.db.scale = Clamp(math.floor(pct + 0.5), 50, 200) / 100
    ns.RequestBarUpdate()
end

function ns.SetButtonSize(size)
    ns.db.buttonSize = Clamp(math.floor(size + 0.5), 24, 96)
    ns.RequestBarUpdate()
end

function ns.SavePosition()
    if not barFrame or not ns.db then
        return
    end
    local point, _, relativePoint, x, y = barFrame:GetPoint()
    ns.db.point = point or "CENTER"
    ns.db.relativePoint = relativePoint or "CENTER"
    ns.db.x = math.floor((x or 0) + 0.5)
    ns.db.y = math.floor((y or 0) + 0.5)
end

-- Verschieben: ohne Sperre normal ziehen, mit Shift immer (auch wenn gesperrt).
-- Nicht im Kampf: die Leiste enthaelt sichere Buttons.
function ns.StartBarMove(requireShift)
    if not barFrame or InCombatLockdown() then
        return
    end
    if requireShift and not IsShiftKeyDown() then
        return
    end
    if not requireShift and ns.db.locked and not IsShiftKeyDown() then
        return
    end
    barFrame:StartMoving()
    barFrame.isMoving = true
end

function ns.StopBarMove()
    if barFrame and barFrame.isMoving then
        barFrame:StopMovingOrSizing()
        barFrame.isMoving = false
        ns.SavePosition()
    end
end

function ns.ResetPosition()
    if not ns.db then
        return
    end
    ns.db.point = ns.DEFAULTS.point
    ns.db.relativePoint = ns.DEFAULTS.relativePoint
    ns.db.x = ns.DEFAULTS.x
    ns.db.y = ns.DEFAULTS.y
    if barFrame and not InCombatLockdown() then
        barFrame:ClearAllPoints()
        barFrame:SetPoint(ns.db.point, UIParent, ns.db.relativePoint, ns.db.x, ns.db.y)
    end
end

function ns.UpdateBar()
    if not barFrame or not ns.db then
        return
    end
    if InCombatLockdown() then
        ns.pendingBarUpdate = true
        return
    end

    if headerText then
        headerText:SetText(ns.L.HEADER_DRAG)
    end

    if not ns.db.enabled then
        for _, btn in ipairs(buttons) do
            btn:Hide()
        end
        barFrame:Hide()
        return
    end

    barFrame:SetScale(ns.db.scale or 1.0)

    local list = {}
    for _, entry in pairs(ns.trackedMobs) do
        table.insert(list, entry)
    end
    table.sort(list, function(a, b)
        return (a.firstSeen or 0) < (b.firstSeen or 0)
    end)

    local maxButtons = math.min(ns.db.maxButtons or 8, MAX_POOL_BUTTONS)
    local count = math.min(#list, maxButtons)
    local size = ns.db.buttonSize or 44
    local spacing = ns.db.spacing or 6
    local vertical = (ns.db.orientation == "VERTICAL")

    for i = 1, MAX_POOL_BUTTONS do
        local btn = buttons[i]
        if i <= count then
            local entry = list[i]
            btn:SetSize(size, size)
            btn:ClearAllPoints()
            if vertical then
                btn:SetPoint("TOPLEFT", barFrame, "TOPLEFT", 0, -((i - 1) * (size + spacing)))
            else
                btn:SetPoint("TOPLEFT", barFrame, "TOPLEFT", (i - 1) * (size + spacing), 0)
            end

            btn.mobName = entry.name
            btn.questTitle = entry.questTitle
            btn.objectiveText = entry.objectiveText
            btn.nameText:SetText(entry.name)
            btn:SetAttribute("macrotext1", BuildMacroText(entry))
            SetPortrait(btn, entry)
            btn:Show()
        else
            btn.mobName = nil
            btn:SetAttribute("macrotext1", "")
            btn:Hide()
        end
    end

    if count > 0 then
        local totalW = vertical and size or (count * size + (count - 1) * spacing)
        local totalH = vertical and (count * size + (count - 1) * spacing) or size
        barFrame:SetSize(totalW, totalH)
        barFrame:Show()
    elseif not ns.db.locked then
        barFrame:SetSize(size * 3, size)
        barFrame:Show()
    else
        barFrame:Hide()
    end

    if headerBar then
        if not ns.db.locked then
            headerBar:Show()
            barFrame:EnableMouse(true)
        else
            headerBar:Hide()
            barFrame:EnableMouse(false)
        end
    end

    ns.UpdateTargetHighlights()
end

function ns.InitUI()
    barFrame = CreateFrame("Frame", "AutoQuestTargetMarkFrame", UIParent)
    barFrame:SetSize(44, 44)
    barFrame:SetPoint(ns.db.point or "CENTER", UIParent, ns.db.relativePoint or "CENTER", ns.db.x or 0, ns.db.y or -180)
    barFrame:SetMovable(true)
    barFrame:SetClampedToScreen(true)
    barFrame:RegisterForDrag("LeftButton")
    barFrame:SetScript("OnDragStart", function()
        ns.StartBarMove(false)
    end)
    barFrame:SetScript("OnDragStop", function()
        ns.StopBarMove()
    end)

    headerBar = CreateFrame("Frame", nil, barFrame, "BackdropTemplate")
    headerBar:SetHeight(16)
    headerBar:SetPoint("BOTTOMLEFT", barFrame, "TOPLEFT", 0, 2)
    headerBar:SetPoint("BOTTOMRIGHT", barFrame, "TOPRIGHT", 0, 2)
    headerBar:SetBackdrop({
        bgFile = "Interface\\Tooltips\\UI-Tooltip-Background",
        edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
        edgeSize = 8,
        insets = { left = 2, right = 2, top = 2, bottom = 2 },
    })
    headerBar:SetBackdropColor(0.05, 0.2, 0.35, 0.85)
    headerBar:SetBackdropBorderColor(0.35, 0.75, 1.0, 0.85)
    headerBar:EnableMouse(true)
    headerBar:RegisterForDrag("LeftButton")
    headerBar:SetScript("OnDragStart", function()
        ns.StartBarMove(false)
    end)
    headerBar:SetScript("OnDragStop", function()
        ns.StopBarMove()
    end)

    headerText = headerBar:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    headerText:SetPoint("CENTER")
    headerText:SetText(ns.L.HEADER_DRAG)

    for i = 1, MAX_POOL_BUTTONS do
        buttons[i] = CreateMobButton(i)
    end

    ns.UpdateBar()
end
