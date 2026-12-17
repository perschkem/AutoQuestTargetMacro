local addonName, ns = ...

local settingsCategory
local panelFrame

local function CreateCheckbox(parent, labelKey, getVal, setVal)
    local cb = CreateFrame("CheckButton", nil, parent, "UICheckButtonTemplate")
    cb:SetSize(24, 24)

    local text = cb:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    text:SetPoint("LEFT", cb, "RIGHT", 4, 0)
    cb.labelText = text

    cb:SetScript("OnClick", function(self)
        setVal(self:GetChecked() and true or false)
    end)

    cb.RefreshValue = function(self)
        text:SetText(ns.L[labelKey])
        self:SetChecked(getVal() and true or false)
    end

    return cb
end

local function CreateSlider(parent, labelKey, minVal, maxVal, step, getVal, setVal)
    local container = CreateFrame("Frame", nil, parent)
    container:SetSize(250, 48)

    local title = container:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    title:SetPoint("TOPLEFT", 0, 0)

    local slider = CreateFrame("Slider", nil, container, "BackdropTemplate")
    slider:SetPoint("TOPLEFT", 0, -18)
    slider:SetSize(230, 16)
    slider:SetOrientation("HORIZONTAL")
    slider:SetMinMaxValues(minVal, maxVal)
    slider:SetValueStep(step)
    slider:SetObeyStepOnDrag(true)
    slider:SetBackdrop({
        bgFile = "Interface\\Buttons\\UI-SliderBar-Background",
        edgeFile = "Interface\\Buttons\\UI-SliderBar-Border",
        tile = true,
        tileSize = 8,
        edgeSize = 8,
        insets = { left = 3, right = 3, top = 6, bottom = 6 },
    })
    slider:SetThumbTexture("Interface\\Buttons\\UI-SliderBar-Button-Horizontal")

    local lowText = container:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    lowText:SetPoint("TOPLEFT", slider, "BOTTOMLEFT", 0, -2)
    lowText:SetText(tostring(minVal))

    local highText = container:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    highText:SetPoint("TOPRIGHT", slider, "BOTTOMRIGHT", 0, -2)
    highText:SetText(tostring(maxVal))

    local function UpdateLabel(val)
        title:SetText(ns.L[labelKey] .. ": |cffffffff" .. tostring(val) .. "|r")
    end

    local initializing = false
    slider:SetScript("OnValueChanged", function(_, value)
        if initializing then
            return
        end
        local rounded = math.floor(value + 0.5)
        UpdateLabel(rounded)
        setVal(rounded)
    end)

    container.RefreshValue = function()
        initializing = true
        local val = getVal()
        slider:SetValue(val)
        UpdateLabel(val)
        initializing = false
    end

    return container
end

local function CreateCycleButton(parent, labelKey, optionsOrder, getLabelForValue, getVal, setVal)
    local container = CreateFrame("Frame", nil, parent)
    container:SetSize(280, 28)

    local lbl = container:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    lbl:SetPoint("LEFT", 0, 0)

    local btn = CreateFrame("Button", nil, container, "UIPanelButtonTemplate")
    btn:SetSize(165, 24)
    btn:SetPoint("LEFT", lbl, "RIGHT", 8, 0)

    local function Refresh()
        lbl:SetText(ns.L[labelKey] .. ":")
        local cur = getVal()
        btn:SetText(getLabelForValue(cur))
    end

    btn:SetScript("OnClick", function()
        local cur = getVal()
        local nextIdx = 1
        for i, v in ipairs(optionsOrder) do
            if v == cur then
                nextIdx = (i % #optionsOrder) + 1
                break
            end
        end
        setVal(optionsOrder[nextIdx])
        Refresh()
    end)

    container.RefreshValue = Refresh
    return container
end

function ns.OpenSettings()
    if InCombatLockdown() then
        ns.Print(ns.L.MSG_NOT_IN_COMBAT)
        return
    end
    if settingsCategory and Settings and Settings.OpenToCategory then
        Settings.OpenToCategory(settingsCategory:GetID())
    end
end

function ns.InitSettings()
    panelFrame = CreateFrame("Frame", "AutoQuestTargetMarkSettingsPanel", UIParent)
    panelFrame:Hide()
    panelFrame.name = "AutoQuestTargetMark"

    local title = panelFrame:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
    title:SetPoint("TOPLEFT", 16, -16)
    title:SetText("AutoQuestTargetMark")

    local subtitle = panelFrame:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    subtitle:SetPoint("TOPLEFT", title, "BOTTOMLEFT", 0, -6)

    local refreshables = {}
    local function Track(widget)
        table.insert(refreshables, widget)
        return widget
    end

    local function RefreshAll()
        subtitle:SetText(ns.L.ADDON_SUBTITLE)
        for _, w in ipairs(refreshables) do
            if w.RefreshValue then
                w:RefreshValue()
            end
        end
    end

    local function TrackFontString(fs, textFn)
        fs.RefreshValue = function()
            textFn(fs)
        end
        table.insert(refreshables, fs)
        return fs
    end

    -- Linke Spalte: Verhalten, Ping, Raid-Marker
    local leftY = -56
    local function PlaceLeft(widget, indent, heightUsed)
        widget:SetPoint("TOPLEFT", panelFrame, "TOPLEFT", 16 + (indent or 0), leftY)
        leftY = leftY - (heightUsed or 30)
    end

    local secBehavior = panelFrame:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    secBehavior:SetPoint("TOPLEFT", panelFrame, "TOPLEFT", 16, leftY)
    TrackFontString(secBehavior, function(fs)
        fs:SetText("|cff33ccff" .. ns.L.SEC_BEHAVIOR .. "|r")
    end)
    leftY = leftY - 24

    PlaceLeft(Track(CreateCheckbox(panelFrame, "OPT_ENABLED",
        function() return ns.db.enabled end,
        function(v) ns.db.enabled = v; ns.RequestBarUpdate() end
    )), 0, 28)

    PlaceLeft(Track(CreateCheckbox(panelFrame, "OPT_AUTO_PLATES",
        function() return ns.db.autoEnablePlates end,
        function(v) ns.db.autoEnablePlates = v; if v then ns.CheckNameplates() end end
    )), 0, 28)

    PlaceLeft(Track(CreateCheckbox(panelFrame, "OPT_LOCKED",
        function() return ns.db.locked end,
        function(v) ns.db.locked = v; ns.RequestBarUpdate() end
    )), 0, 32)

    PlaceLeft(Track(CreateCheckbox(panelFrame, "OPT_PING_ENABLED",
        function() return ns.db.pingEnabled end,
        function(v) ns.db.pingEnabled = v; ns.RequestBarUpdate() end
    )), 0, 26)

    local pingHint = panelFrame:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    pingHint:SetPoint("TOPLEFT", panelFrame, "TOPLEFT", 42, leftY)
    TrackFontString(pingHint, function(fs)
        fs:SetText("|cffaaaaaa" .. ns.L.OPT_PING_HINT .. "|r")
    end)
    leftY = leftY - 22

    PlaceLeft(Track(CreateCycleButton(panelFrame, "OPT_PING_TYPE",
        { "auto", "attack", "warning", "assist", "onmyway" },
        function(v) return ns.L["PING_" .. tostring(v)] end,
        function() return ns.db.pingType end,
        function(v) ns.db.pingType = v; ns.RequestBarUpdate() end
    )), 20, 34)

    PlaceLeft(Track(CreateCheckbox(panelFrame, "OPT_MARKER_ENABLED",
        function() return ns.db.raidMarkerEnabled end,
        function(v) ns.db.raidMarkerEnabled = v; ns.RequestBarUpdate() end
    )), 0, 28)

    PlaceLeft(Track(CreateCycleButton(panelFrame, "OPT_MARKER",
        { 8, 7, 6, 5, 4, 3, 2, 1 },
        function(v) return ns.L["MARKER_" .. tostring(v)] end,
        function() return ns.db.raidMarker end,
        function(v) ns.db.raidMarker = v; ns.RequestBarUpdate() end
    )), 20, 32)

    PlaceLeft(Track(CreateCheckbox(panelFrame, "OPT_ROTATE_MARKERS",
        function() return ns.db.rotateMarkers end,
        function(v) ns.db.rotateMarkers = v; ns.RequestBarUpdate() end
    )), 20, 28)

    PlaceLeft(Track(CreateCheckbox(panelFrame, "OPT_SKIP_TAPPED",
        function() return ns.db.skipTapped end,
        function(v) ns.db.skipTapped = v end
    )), 20, 28)

    PlaceLeft(Track(CreateCycleButton(panelFrame, "OPT_LANGUAGE",
        { "AUTO", "deDE", "enUS" },
        function(v) return ns.L["LANG_" .. tostring(v)] end,
        function() return ns.db.language end,
        function(v)
            ns.db.language = v
            RefreshAll()
            ns.RequestBarUpdate()
        end
    )), 0, 34)

    PlaceLeft(Track(CreateCheckbox(panelFrame, "OPT_DEBUG",
        function() return ns.db.debug end,
        function(v) ns.db.debug = v end
    )), 0, 32)

    -- Rechte Spalte: Layout, Timeout, Aktionen
    local rightX = 350
    local rightY = -56
    local function PlaceRight(widget, heightUsed)
        widget:SetPoint("TOPLEFT", panelFrame, "TOPLEFT", rightX, rightY)
        rightY = rightY - (heightUsed or 34)
    end

    local secLayout = panelFrame:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    secLayout:SetPoint("TOPLEFT", panelFrame, "TOPLEFT", rightX, rightY)
    TrackFontString(secLayout, function(fs)
        fs:SetText("|cff33ccff" .. ns.L.SEC_LAYOUT .. "|r")
    end)
    rightY = rightY - 26

    PlaceRight(Track(CreateCycleButton(panelFrame, "OPT_ORIENTATION",
        { "HORIZONTAL", "VERTICAL" },
        function(v) return ns.L["ORIENT_" .. tostring(v)] end,
        function() return ns.db.orientation end,
        function(v) ns.db.orientation = v; ns.RequestBarUpdate() end
    )), 42)

    PlaceRight(Track(CreateSlider(panelFrame, "OPT_TIMEOUT", 0, 600, 30,
        function() return ns.db.timeoutSeconds end,
        function(v) ns.db.timeoutSeconds = v end
    )), 60)

    PlaceRight(Track(CreateSlider(panelFrame, "OPT_MAX_BUTTONS", 3, 12, 1,
        function() return ns.db.maxButtons end,
        function(v) ns.db.maxButtons = v; ns.RequestBarUpdate() end
    )), 60)

    PlaceRight(Track(CreateSlider(panelFrame, "OPT_SCALE", 50, 200, 5,
        function() return math.floor((ns.db.scale or 1) * 100 + 0.5) end,
        function(v) ns.SetBarScalePercent(v) end
    )), 60)

    PlaceRight(Track(CreateSlider(panelFrame, "OPT_BUTTON_SIZE", 24, 96, 2,
        function() return ns.db.buttonSize end,
        function(v) ns.SetButtonSize(v) end
    )), 60)

    PlaceRight(Track(CreateSlider(panelFrame, "OPT_SPACING", 0, 20, 1,
        function() return ns.db.spacing end,
        function(v) ns.db.spacing = v; ns.RequestBarUpdate() end
    )), 60)

    local testBtn = CreateFrame("Button", nil, panelFrame, "UIPanelButtonTemplate")
    testBtn:SetSize(180, 26)
    testBtn:SetPoint("TOPLEFT", panelFrame, "TOPLEFT", rightX, rightY - 6)
    testBtn:SetScript("OnClick", function()
        ns.ToggleTestMode()
    end)
    TrackFontString(testBtn, function(b)
        b:SetText(ns.L.BTN_TEST)
    end)

    local resetBtn = CreateFrame("Button", nil, panelFrame, "UIPanelButtonTemplate")
    resetBtn:SetSize(180, 26)
    resetBtn:SetPoint("TOPLEFT", testBtn, "BOTTOMLEFT", 0, -8)
    resetBtn:SetScript("OnClick", function()
        ns.ResetPosition()
        ns.Print(ns.L.MSG_POS_RESET)
    end)
    TrackFontString(resetBtn, function(b)
        b:SetText(ns.L.BTN_RESET)
    end)

    local slashHint = panelFrame:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    slashHint:SetPoint("TOPLEFT", resetBtn, "BOTTOMLEFT", 0, -14)
    slashHint:SetWidth(260)
    slashHint:SetJustifyH("LEFT")
    TrackFontString(slashHint, function(fs)
        fs:SetText(ns.L.SLASH_HINT)
    end)

    panelFrame:SetScript("OnShow", RefreshAll)
    RefreshAll()

    if Settings and Settings.RegisterCanvasLayoutCategory and Settings.RegisterAddOnCategory then
        settingsCategory = Settings.RegisterCanvasLayoutCategory(panelFrame, panelFrame.name)
        Settings.RegisterAddOnCategory(settingsCategory)
    end

    SLASH_AUTOQUESTTARGETMARK1 = "/aqtm"
    SLASH_AUTOQUESTTARGETMARK2 = "/aqtmark"
    SLASH_AUTOQUESTTARGETMARK3 = "/autoquesttargetmark"
    SlashCmdList["AUTOQUESTTARGETMARK"] = function(msg)
        local cmd = (msg or ""):lower():match("^%s*(%S*)") or ""
        local num = tonumber((msg or ""):match("^%s*%S+%s+(%-?[%d%.]+)"))
        if cmd == "lock" then
            ns.db.locked = true
            ns.RequestBarUpdate()
            ns.Print(ns.L.MSG_LOCKED)
        elseif cmd == "unlock" then
            ns.db.locked = false
            ns.RequestBarUpdate()
            ns.Print(ns.L.MSG_UNLOCKED)
        elseif cmd == "ping" then
            ns.db.pingEnabled = not ns.db.pingEnabled
            ns.RequestBarUpdate()
            ns.Print(ns.db.pingEnabled and ns.L.MSG_PING_ON or ns.L.MSG_PING_OFF)
            if ns.db.pingEnabled and not ns.PingAvailable() then
                ns.Print(ns.L.MSG_PING_UNAVAILABLE)
            end
        elseif cmd == "test" then
            ns.ToggleTestMode()
        elseif cmd == "debug" then
            ns.db.debug = not ns.db.debug
            ns.Print(ns.db.debug and ns.L.MSG_DEBUG_ON or ns.L.MSG_DEBUG_OFF)
        elseif cmd == "apicheck" then
            ns.RunApiCheck()
        elseif cmd == "plates" then
            ns.db.autoEnablePlates = not ns.db.autoEnablePlates
            ns.Print(ns.L.OPT_AUTO_PLATES .. ": " .. (ns.db.autoEnablePlates and "AN/ON" or "AUS/OFF"))
            ns.CheckNameplates()
        elseif cmd == "scale" then
            if num then
                ns.SetBarScalePercent(num)
            end
            ns.Print(string.format(ns.L.MSG_SCALE, math.floor((ns.db.scale or 1) * 100 + 0.5)))
        elseif cmd == "size" then
            if num then
                ns.SetButtonSize(num)
            end
            ns.Print(string.format(ns.L.MSG_SIZE, ns.db.buttonSize))
        elseif cmd == "add" then
            ns.AddToBar((msg or ""):match("^%s*%S+%s*(.*)$"))
        elseif cmd == "nearby" then
            ns.DumpNearby()
        elseif cmd == "scan" then
            ns.DumpTooltip()
        elseif cmd == "forget" then
            ns.ForgetLearned()
        elseif cmd == "reset" then
            ns.ResetPosition()
            ns.Print(ns.L.MSG_POS_RESET)
        else
            ns.OpenSettings()
        end
    end
end
