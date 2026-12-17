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

-- Farben
local BORDER_NORMAL = { 0.22, 0.24, 0.28 }
local BORDER_TARGET = { 1.00, 0.80, 0.20 }
local NAME_NORMAL = { 0.95, 0.95, 0.95 }
local NAME_TARGET = { 1.00, 0.82, 0.25 }
local FALLBACK_ICON = "Interface\\GossipFrame\\AvailableQuestIcon"

-- 2D-Portrait von einer sichtbaren Einheit. Das Bild bleibt auf dem Button, auch wenn der
-- Mob spaeter ausser Reichweite ist. (Das 3D-Modell zeigte fuer ungecachte Kreaturen ein blaues "?".)
local function SetPortrait(btn, entry)
    if btn.portraitName == entry.name then
        return
    end
    local unit = ns.FindVisibleUnitByName(entry.name)
    if unit and SetPortraitTexture and pcall(SetPortraitTexture, btn.portrait, unit, true) then
        btn.portraitName = entry.name
        btn.portrait:Show()
        btn.fallbackIcon:Hide()
        return
    end
    btn.portrait:Hide()
    btn.fallbackIcon:Show()
end

-- Fehlende Portraits nachholen, sobald der Mob sichtbar wird (laeuft auch im Kampf)
function ns.RefreshPortraits()
    for _, btn in ipairs(buttons) do
        if btn:IsShown() and btn.mobName and btn.portraitName ~= btn.mobName then
            local entry = ns.trackedMobs[btn.mobName]
            if entry then
                SetPortrait(btn, entry)
            end
        end
    end
end

local function ProgressOf(entry)
    local text = entry.objectiveText
    if type(text) ~= "string" then
        return ""
    end
    local have, need = text:match("(%d+)%s*/%s*(%d+)")
    if have then
        return have .. "/" .. need
    end
    return ""
end

-- Groessenabhaengige Teile eines Buttons anordnen (kompakt: alles innerhalb des Quadrats)
local function LayoutButton(btn, size)
    btn:SetSize(size, size)
    local inset = (size >= 40) and 2 or 1
    for _, region in ipairs({ btn.inner, btn.portrait, btn.hover }) do
        region:ClearAllPoints()
        region:SetPoint("TOPLEFT", inset, -inset)
        region:SetPoint("BOTTOMRIGHT", -inset, inset)
    end
    btn.fallbackIcon:SetSize(size * 0.45, size * 0.45)
    btn.fallbackIcon:ClearAllPoints()
    btn.fallbackIcon:SetPoint("CENTER", 0, size * 0.08)

    local fontSize = math.max(8, math.floor(size * 0.2 + 0.5))
    local stripHeight = fontSize + 4
    btn.nameStrip:ClearAllPoints()
    btn.nameStrip:SetPoint("BOTTOMLEFT", inset, inset)
    btn.nameStrip:SetPoint("BOTTOMRIGHT", -inset, inset)
    btn.nameStrip:SetHeight(stripHeight)
    btn.nameText:SetFont(STANDARD_TEXT_FONT, fontSize, "OUTLINE")
    btn.nameText:ClearAllPoints()
    btn.nameText:SetPoint("BOTTOMLEFT", inset + 1, inset + 2)
    btn.nameText:SetPoint("BOTTOMRIGHT", -inset - 1, inset + 2)

    btn.progressText:SetFont(STANDARD_TEXT_FONT, fontSize, "OUTLINE")
    btn.progressText:ClearAllPoints()
    btn.progressText:SetPoint("TOPRIGHT", -inset - 1, -inset - 1)

    local markerSize = math.max(10, math.floor(size * 0.32 + 0.5))
    btn.markerIcon:SetSize(markerSize, markerSize)
    btn.markerIcon:ClearAllPoints()
    btn.markerIcon:SetPoint("TOPLEFT", inset, -inset)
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

    -- Optik: quadratisch, dunkler Hintergrund, Rahmen (gold = aktuelles Ziel),
    -- Name im Streifen unten, Fortschritt oben rechts, Raid-Marker oben links
    local ring = btn:CreateTexture(nil, "BACKGROUND", nil, 0)
    ring:SetAllPoints()
    ring:SetColorTexture(1, 1, 1, 1)
    ring:SetVertexColor(unpack(BORDER_NORMAL))
    btn.ring = ring

    local inner = btn:CreateTexture(nil, "BACKGROUND", nil, 1)
    inner:SetColorTexture(0.05, 0.05, 0.07, 1)
    btn.inner = inner

    local portrait = btn:CreateTexture(nil, "ARTWORK", nil, 0)
    portrait:SetTexCoord(0.12, 0.88, 0.08, 0.84)
    portrait:Hide()
    btn.portrait = portrait

    local fallbackIcon = btn:CreateTexture(nil, "ARTWORK", nil, 1)
    fallbackIcon:SetTexture(FALLBACK_ICON)
    btn.fallbackIcon = fallbackIcon

    local hover = btn:CreateTexture(nil, "HIGHLIGHT")
    hover:SetColorTexture(1, 1, 1, 0.14)
    btn.hover = hover

    local nameStrip = btn:CreateTexture(nil, "OVERLAY", nil, 0)
    nameStrip:SetColorTexture(0, 0, 0, 0.6)
    btn.nameStrip = nameStrip

    local markerIcon = btn:CreateTexture(nil, "OVERLAY", nil, 2)
    markerIcon:Hide()
    btn.markerIcon = markerIcon

    local progressText = btn:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    progressText:SetJustifyH("RIGHT")
    progressText:SetTextColor(1, 1, 1)
    btn.progressText = progressText

    local nameText = btn:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    nameText:SetJustifyH("CENTER")
    nameText:SetWordWrap(false)
    nameText:SetTextColor(unpack(NAME_NORMAL))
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
            local isTarget = targetName and targetName == btn.mobName
            btn.ring:SetVertexColor(unpack(isTarget and BORDER_TARGET or BORDER_NORMAL))
            btn.nameText:SetTextColor(unpack(isTarget and NAME_TARGET or NAME_NORMAL))

            local unit = ns.FindVisibleUnitByName(btn.mobName)
            local idx = unit and ns.ReadRaidMarker(unit)
            if idx and SetRaidTargetIconTexture then
                SetRaidTargetIconTexture(btn.markerIcon, idx)
                btn.markerIcon:Show()
            else
                btn.markerIcon:Hide()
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
    local step = size + spacing

    -- Buttons behalten ihren Mob, damit das Portrait nicht verloren geht
    local shownNames = {}
    for i = 1, count do
        shownNames[list[i].name] = true
    end
    local byName, free = {}, {}
    for i = 1, MAX_POOL_BUTTONS do
        local btn = buttons[i]
        if btn.mobName and shownNames[btn.mobName] and not byName[btn.mobName] then
            byName[btn.mobName] = btn
        else
            btn.mobName = nil
            btn.portraitName = nil
            table.insert(free, btn)
        end
    end

    for slot = 1, count do
        local entry = list[slot]
        local btn = byName[entry.name] or table.remove(free, 1)
        LayoutButton(btn, size)
        btn:ClearAllPoints()
        if vertical then
            btn:SetPoint("TOPLEFT", barFrame, "TOPLEFT", 0, -((slot - 1) * step))
        else
            btn:SetPoint("TOPLEFT", barFrame, "TOPLEFT", (slot - 1) * step, 0)
        end
        btn.mobName = entry.name
        btn.questTitle = entry.questTitle
        btn.objectiveText = entry.objectiveText
        btn.nameText:SetText(entry.name)
        btn.progressText:SetText(ProgressOf(entry))
        btn:SetAttribute("macrotext1", BuildMacroText(entry))
        SetPortrait(btn, entry)
        btn:Show()
    end
    for _, btn in ipairs(free) do
        btn:SetAttribute("macrotext1", "")
        btn.markerIcon:Hide()
        btn:Hide()
    end

    local showPlaceholder = false
    if count > 0 then
        local length = count * size + (count - 1) * spacing
        if vertical then
            barFrame:SetSize(size, length)
        else
            barFrame:SetSize(length, size)
        end
        barFrame:Show()
    elseif not ns.db.locked then
        barFrame:SetSize(math.max(size * 3, 150), size)
        showPlaceholder = true
        barFrame:Show()
    else
        barFrame:Hide()
    end
    if barFrame.placeholder then
        barFrame.placeholder:SetShown(showPlaceholder)
        barFrame.placeholderText:SetShown(showPlaceholder)
        barFrame.placeholderText:SetText(ns.L.EMPTY_HINT)
    end

    if headerBar then
        headerBar:SetWidth(math.max(barFrame:GetWidth(), 100))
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

    -- Platzhalter, wenn die Leiste entsperrt und leer ist
    local placeholder = barFrame:CreateTexture(nil, "BACKGROUND")
    placeholder:SetAllPoints()
    placeholder:SetColorTexture(0, 0, 0, 0.35)
    placeholder:Hide()
    barFrame.placeholder = placeholder
    local placeholderText = barFrame:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
    placeholderText:SetPoint("CENTER")
    placeholderText:Hide()
    barFrame.placeholderText = placeholderText

    headerBar = CreateFrame("Frame", nil, barFrame)
    headerBar:SetHeight(18)
    headerBar:SetPoint("BOTTOMLEFT", barFrame, "TOPLEFT", 0, 3)
    local headerBg = headerBar:CreateTexture(nil, "BACKGROUND")
    headerBg:SetAllPoints()
    headerBg:SetColorTexture(0, 0, 0, 0.6)
    local headerLine = headerBar:CreateTexture(nil, "BORDER")
    headerLine:SetPoint("BOTTOMLEFT")
    headerLine:SetPoint("BOTTOMRIGHT")
    headerLine:SetHeight(1)
    headerLine:SetColorTexture(1, 0.8, 0.2, 0.7)
    headerBar:EnableMouse(true)
    headerBar:RegisterForDrag("LeftButton")
    headerBar:SetScript("OnDragStart", function()
        ns.StartBarMove(false)
    end)
    headerBar:SetScript("OnDragStop", function()
        ns.StopBarMove()
    end)

    headerText = headerBar:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    headerText:SetPoint("LEFT", 6, 0)
    headerText:SetText(ns.L.HEADER_DRAG)

    for i = 1, MAX_POOL_BUTTONS do
        buttons[i] = CreateMobButton(i)
    end

    ns.UpdateBar()
end
