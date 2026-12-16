-- src/alerts.lua
-- Audio notification controller with per-alert-type cooldown/debounce,
-- user toggle & volume enforcement, and clean resource unloading on shutdown.

local constants = require("src/constants")
local state = require("src/state")

local alerts = {}

local ALERT_CONFIG = {
    EMPOWERED_BIKE_CHANGED = { sound = "switch", toggle = "alertOnEmpoweredSwitch", skill = "agility" },
    EMPOWERED_CRYSTAL_CHANGED = { sound = "switch", toggle = "alertOnEmpoweredSwitch", skill = "divination" },
    ROCKERTUNITY_SPAWNED = { sound = "switch", toggle = "enableMining", skill = "mining" },
    RIDING_WRONG_BIKE = { sound = "idle", toggle = "alertOnWrongNode", skill = "agility" },
    AGILITY_IDLE = { sound = "idle", toggle = "alertOnIdle", skill = "agility" },
    DIVINATION_IDLE = { sound = "idle", toggle = "alertOnIdle", skill = "divination" },
    MINING_IDLE = { sound = "idle", toggle = "alertOnIdle", skill = "mining" },
    AGILITY_CAP_REACHED = { sound = "idle", toggle = "enableAgility", skill = "agility" },
    DIVINATION_CAP_REACHED = { sound = "idle", toggle = "enableDivination", skill = "divination" },
}

local loadedResources = {}
local activeHandles = {}
local lastFiredAt = {}
local listenerTokens = {}

local function getResource(soundKey)
    if loadedResources[soundKey] ~= nil then
        return loadedResources[soundKey]
    end
    if Plugin == nil or Plugin.resources == nil then
        return nil
    end
    local resourceName = (soundKey == "switch") and "alert_switch" or "alert_idle"
    local res = Plugin.resources[resourceName]
    if res ~= nil then
        loadedResources[soundKey] = res
    end
    return res
end

local function stopFinishedOrChannel(soundKey)
    local handle = activeHandles[soundKey]
    if handle ~= nil then
        pcall(function()
            if handle.Stop then
                handle:Stop()
            end
        end)
        activeHandles[soundKey] = nil
    end
end

local function isAlertEnabled(alertType)
    local cfg = ALERT_CONFIG[alertType]
    if cfg == nil then
        return false
    end
    if not state.settings.enableSoundAlerts then
        return false
    end
    if (state.settings.alertVolume or 0) <= 0 then
        return false
    end
    if not state.zone.inZone then
        return false
    end
    if cfg.skill ~= nil then
        local sub = state.zone.subArea
        if sub ~= cfg.skill or state.activeSkill ~= cfg.skill then
            return false
        end
    end
    if cfg.toggle and not state.settings[cfg.toggle] then
        return false
    end
    return true
end

function alerts.Trigger(alertType, nowSeconds)
    local cfg = ALERT_CONFIG[alertType]
    if cfg == nil or not isAlertEnabled(alertType) then
        return false
    end

    local now = nowSeconds or state.nowSeconds or 0
    local cooldown = math.max(0, tonumber(state.settings.alertCooldownSeconds) or 3)
    local prev = lastFiredAt[alertType]
    if prev ~= nil and (now - prev) < cooldown then
        return false
    end
    lastFiredAt[alertType] = now

    if audio == nil or audio.Play == nil then
        return false
    end

    local res = getResource(cfg.sound)
    if res == nil then
        return false
    end

    stopFinishedOrChannel(cfg.sound)

    local ok, handle = pcall(function()
        local volume = constants.Clamp((tonumber(state.settings.alertVolume) or 50) / 100.0, 0.0, 1.0)
        if audio.SoundPlaybackParams and audio.SoundPlaybackParams.new then
            local params = audio.SoundPlaybackParams.new()
            if audio.SoundType and audio.SoundType.SCRIPT ~= nil then
                params.type = audio.SoundType.SCRIPT
            end
            if audio.AudioBus and audio.AudioBus.MASTER ~= nil then
                params.audioBus = audio.AudioBus.MASTER
            end
            params.volume = volume
            params.numLoops = 0
            params.delayTick = 0
            if audio.EmitterShape and audio.EmitterShape.NONE ~= nil then
                params.emitterShape = audio.EmitterShape.NONE
            end
            return audio.Play(res, params)
        end
        return audio.Play(res)
    end)

    if ok and handle ~= nil then
        activeHandles[cfg.sound] = handle
        return true
    end
    return ok
end

function alerts.ResetCooldowns()
    lastFiredAt = {}
end

function alerts.Init()
    alerts.Shutdown()

    -- Cache references to bundled Ogg Vorbis audio resources (audio resources do not use :Load()).
    getResource("switch")
    getResource("idle")

    for alertType, _ in pairs(ALERT_CONFIG) do
        local capturedType = alertType
        local token = state.Subscribe(capturedType, function()
            alerts.Trigger(capturedType, state.nowSeconds)
        end)
        if token ~= nil then
            listenerTokens[#listenerTokens + 1] = { event = capturedType, token = token }
        end
    end
end

function alerts.Shutdown()
    for _, sub in ipairs(listenerTokens) do
        state.Unsubscribe(sub.event, sub.token)
    end
    listenerTokens = {}

    for key, _ in pairs(activeHandles) do
        stopFinishedOrChannel(key)
    end
    activeHandles = {}

    for key, res in pairs(loadedResources) do
        if audio and audio.StopSoundsUsingResource then
            pcall(function()
                audio.StopSoundsUsingResource(res)
            end)
        end
        loadedResources[key] = nil
    end

    lastFiredAt = {}
end

return alerts
