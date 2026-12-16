-- src/storage.lua
-- Typed PersistentDB wrapper with global settings ("settings:*") and
-- per-character progress scoping when trackingAccess is granted.

local constants = require("src/constants")
local state = require("src/state")

local storage = {}

local SETTING_TYPES = {
    enableAgility = "bool",
    enableDivination = "bool",
    enableMining = "bool",
    showWorldOverlays = "bool",
    overlaysAlwaysOnTop = "bool",
    showLettersTracker = "bool",
    enableSoundAlerts = "bool",
    alertOnEmpoweredSwitch = "bool",
    alertOnWrongNode = "bool",
    alertOnIdle = "bool",
    alertVolume = "int",
    idleThresholdSeconds = "int",
    alertCooldownSeconds = "int",
    alwaysShowHud = "bool",
    hudX = "int",
    hudY = "int",
}

local function dbAvailable()
    return PersistentDB ~= nil
end

local function safeGetBool(key, defaultVal)
    if not dbAvailable() then
        return defaultVal
    end
    local ok, val = pcall(function()
        return PersistentDB:GetBool(key)
    end)
    if ok and val ~= nil then
        return val
    end
    return defaultVal
end

local function safeGetInt(key, defaultVal)
    if not dbAvailable() then
        return defaultVal
    end
    local ok, val = pcall(function()
        return PersistentDB:GetInt(key)
    end)
    if ok and val ~= nil then
        return val
    end
    return defaultVal
end

local function safeGetFloat(key, defaultVal)
    if not dbAvailable() then
        return defaultVal
    end
    local ok, val = pcall(function()
        return PersistentDB:GetFloat(key)
    end)
    if ok and val ~= nil then
        return val
    end
    return defaultVal
end

local function safeGetStructured(key)
    if not dbAvailable() then
        return nil
    end
    local ok, val = pcall(function()
        return PersistentDB:GetStructuredData(key)
    end)
    if ok and type(val) == "table" then
        return val
    end
    return nil
end

local function safeSetBool(key, val)
    if not dbAvailable() then
        return false
    end
    local ok, res = pcall(function()
        return PersistentDB:SetBool(key, val == true)
    end)
    return ok and res ~= false
end

local function safeSetInt(key, val)
    if not dbAvailable() then
        return false
    end
    local intVal = math.floor(tonumber(val) or 0)
    local ok, res = pcall(function()
        return PersistentDB:SetInt(key, intVal)
    end)
    return ok and res ~= false
end

local function safeSetFloat(key, val)
    if not dbAvailable() then
        return false
    end
    local floatVal = (tonumber(val) or 0) + 0.0
    local ok, res = pcall(function()
        return PersistentDB:SetFloat(key, floatVal)
    end)
    return ok and res ~= false
end

local function safeSetStructured(key, tbl)
    if not dbAvailable() or type(tbl) ~= "table" then
        return false
    end
    local ok, res = pcall(function()
        return PersistentDB:SetStructuredData(key, tbl)
    end)
    return ok and res ~= false
end

local function resolveTrackingNamespace()
    if Plugin and Plugin.HasPermission and PluginPermissions and PluginPermissions.trackingAccess then
        local okPerm, granted = pcall(function()
            return Plugin.HasPermission(PluginPermissions.trackingAccess)
        end)
        if okPerm and granted and Player and Player.GetTrackingID then
            local isAvail = true
            if Player.IsAvailable then
                local okAvail, avail = pcall(function()
                    return Player.IsAvailable()
                end)
                isAvail = okAvail and avail == true
            end
            if isAvail then
                local okId, trackingId = pcall(function()
                    return Player.GetTrackingID()
                end)
                if okId and trackingId ~= nil and tostring(trackingId) ~= "" then
                    return "char:" .. tostring(trackingId) .. ":", true
                end
            end
        end
    end
    return "default:", false
end

function storage.LoadSettings()
    for key, defaultVal in pairs(constants.DEFAULT_SETTINGS) do
        local dbKey = "settings:" .. key
        local kind = SETTING_TYPES[key]
        if kind == "bool" then
            state.settings[key] = safeGetBool(dbKey, defaultVal)
        elseif kind == "int" then
            state.settings[key] = safeGetInt(dbKey, defaultVal)
        elseif kind == "float" then
            state.settings[key] = safeGetFloat(dbKey, defaultVal)
        end
    end
end

function storage.SaveSetting(key, value)
    if SETTING_TYPES[key] == nil then
        return false
    end
    state.settings[key] = value
    local dbKey = "settings:" .. key
    local kind = SETTING_TYPES[key]
    if kind == "bool" then
        return safeSetBool(dbKey, value)
    elseif kind == "int" then
        return safeSetInt(dbKey, value)
    elseif kind == "float" then
        return safeSetFloat(dbKey, value)
    end
    return false
end

function storage.SaveAllSettings()
    for key, _ in pairs(SETTING_TYPES) do
        storage.SaveSetting(key, state.settings[key])
    end
end

function storage.LoadProgress()
    local ns = state.trackingNamespace or "default:"

    state.agility.baselineXp = constants.Clamp(
        safeGetFloat(ns .. "agilityBaselineXp", 0.0),
        0,
        constants.XP_CAP
    )
    state.agility.capReached = safeGetBool(ns .. "agilityCapReached", false)
    state.divination.baselineXp = constants.Clamp(
        safeGetFloat(ns .. "divinationBaselineXp", 0.0),
        0,
        constants.XP_CAP
    )
    state.divination.capReached = safeGetBool(ns .. "divinationCapReached", false)
    state.lettersCollapsed = safeGetBool(ns .. "lettersCollapsed", false)

    state.RecomputeAccruedXp("agility")
    state.RecomputeAccruedXp("divination")

    local savedLetters = safeGetStructured(ns .. "letters")
    if savedLetters ~= nil then
        for i, letterState in ipairs(state.letters) do
            local rec = savedLetters[letterState.id] or savedLetters[i]
            if type(rec) == "table" then
                letterState.obtained = rec.obtained == true
                letterState.handedIn = rec.handedIn == true
                if letterState.handedIn then
                    letterState.obtained = true
                end
            end
        end
    end
    state.dirtyProgress = false
end

function storage.SaveProgress()
    local ns = state.trackingNamespace or "default:"

    -- Roll unpersisted session XP into baseline only on flush/save if cap var is unavailable,
    -- while keeping live state.sessionXp intact for the current session display.
    local agiTotal = state.agility.baselineXp or 0
    if state.agility.varCapXp == nil then
        agiTotal = constants.Clamp(agiTotal + (state.agility.sessionXp or 0), 0, constants.XP_CAP)
    end
    local divTotal = state.divination.baselineXp or 0
    if state.divination.varCapXp == nil then
        divTotal = constants.Clamp(divTotal + (state.divination.sessionXp or 0), 0, constants.XP_CAP)
    end

    safeSetFloat(ns .. "agilityBaselineXp", agiTotal)
    safeSetBool(ns .. "agilityCapReached", state.agility.capReached == true)
    safeSetFloat(ns .. "divinationBaselineXp", divTotal)
    safeSetBool(ns .. "divinationCapReached", state.divination.capReached == true)
    safeSetBool(ns .. "lettersCollapsed", state.lettersCollapsed == true)

    -- Store strictly primitive Lua tables (never Proxy usertypes).
    local lettersTable = {}
    for _, entry in ipairs(state.letters) do
        lettersTable[entry.id] = {
            obtained = entry.obtained == true,
            handedIn = entry.handedIn == true,
        }
    end
    safeSetStructured(ns .. "letters", lettersTable)
    state.dirtyProgress = false
end

function storage.RefreshCharacterScope()
    if state.trackingIdResolved then
        return false
    end
    local ns, resolved = resolveTrackingNamespace()
    if resolved and ns ~= state.trackingNamespace then
        if state.dirtyProgress then
            storage.SaveProgress()
        end
        state.trackingNamespace = ns
        state.trackingIdResolved = true
        storage.LoadProgress()
        state.Emit("STATE_UPDATED", { reason = "character_scope" })
        return true
    elseif resolved then
        state.trackingIdResolved = true
    end
    return false
end

function storage.LoadAll()
    storage.LoadSettings()
    local ns, resolved = resolveTrackingNamespace()
    state.trackingNamespace = ns
    state.trackingIdResolved = resolved
    storage.LoadProgress()
end

function storage.Flush()
    storage.SaveAllSettings()
    storage.SaveProgress()
end

return storage
