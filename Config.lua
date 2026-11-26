local addonName, ns = ...

ns.addonName = addonName
ns.DEFAULTS = {
    enabled = true,
    locked = false,
    language = "AUTO", -- "AUTO", "enUS", "deDE"
    pingEnabled = true,
    pingType = "auto", -- "auto", "attack", "warning", "assist", "onmyway"
    raidMarkerEnabled = true,
    raidMarker = 8, -- 8 = Skull / Totenkopf
    rotateMarkers = false,
    skipTapped = true,
    timeoutSeconds = 60,
    maxButtons = 8,
    buttonSize = 44,
    spacing = 6,
    orientation = "HORIZONTAL", -- "HORIZONTAL" | "VERTICAL"
    scale = 1.0,
    point = "CENTER",
    relativePoint = "CENTER",
    x = 0,
    y = -180,
    debug = false,
}

function ns.Print(msg)
    DEFAULT_CHAT_FRAME:AddMessage("|cff33ccff[AutoQuestTargetMacro]|r " .. tostring(msg))
end

function ns.Debug(msg)
    if ns.db and ns.db.debug then
        DEFAULT_CHAT_FRAME:AddMessage("|cff999999[AQTM Debug]|r " .. tostring(msg))
    end
end

function ns.IsSecret(val)
    return issecretvalue ~= nil and issecretvalue(val)
end

function ns.SafeString(val)
    if val == nil or ns.IsSecret(val) then
        return nil
    end
    if type(val) == "string" then
        return val
    end
    return tostring(val)
end

function ns.InitDB()
    if type(AutoQuestTargetMacroDB) ~= "table" then
        AutoQuestTargetMacroDB = {}
    end
    for k, v in pairs(ns.DEFAULTS) do
        if AutoQuestTargetMacroDB[k] == nil then
            AutoQuestTargetMacroDB[k] = v
        end
    end
    ns.db = AutoQuestTargetMacroDB
end
