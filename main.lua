-- main.lua
-- Entry point for the Empty Throne Room Helper plugin (RuneScape 3 Client API, Lua 5.4.8).
-- Strictly read-only: performs no gameplay automation, no hidden-state prediction,
-- and no external network calls.

local constants = require("src/constants")
local state = require("src/state")
local storage = require("src/storage")
local zone = require("src/zone")
local alerts = require("src/alerts")
local detectors = require("src/detectors")
local world_overlay = require("src/world_overlay")
local hud = require("src/hud")
local settings = require("src/settings")

local HOOK_LOGIC = "etr_logic"
local HOOK_VAR = "etr_var_transmit"
local HOOK_CHAT = "etr_chat_message"
local HOOK_PERM = "etr_optional_perm"

local OUTSIDE_TICK_INTERVAL = math.max(1, math.floor(constants.SCAN_INTERVAL_OUTSIDE_SECONDS * constants.LOGIC_TICKS_PER_SECOND))
local INSIDE_TICK_INTERVAL = math.max(1, math.floor(constants.SCAN_INTERVAL_INSIDE_SECONDS * constants.LOGIC_TICKS_PER_SECOND))
local SCOPE_POLL_INTERVAL = 100     -- 2.0s
local AUTOSAVE_INTERVAL_TICKS = 750 -- 15.0s

local lastOutsideCheckTick = -OUTSIDE_TICK_INTERVAL
local lastInsideCheckTick = -INSIDE_TICK_INTERVAL
local lastScopePollTick = -SCOPE_POLL_INTERVAL
local lastAutosaveTick = 0
local logicSubscribed = false
local varSubscribed = false
local chatSubscribed = false
local permSubscribed = false
local isShutdown = false

local function hasChatPermission()
    if Plugin == nil or Plugin.HasPermission == nil or PluginPermissions == nil or PluginPermissions.chatAccess == nil then
        return false
    end
    local ok, granted = pcall(function()
        return Plugin.HasPermission(PluginPermissions.chatAccess)
    end)
    return ok and granted == true
end

local function onLogicTick(logicEvent)
    if isShutdown then
        return
    end

    local tick = (logicEvent and logicEvent.logicTick) or 0
    local nowSeconds = tick / constants.LOGIC_TICKS_PER_SECOND
    state.nowSeconds = nowSeconds

    -- Periodically check for delayed Player.GetTrackingID() resolution after login.
    if not state.trackingIdResolved and (tick - lastScopePollTick) >= SCOPE_POLL_INTERVAL then
        lastScopePollTick = tick
        storage.RefreshCharacterScope()
    end

    local wasInZone = state.zone.inZone == true
    local requiredInterval = wasInZone and INSIDE_TICK_INTERVAL or OUTSIDE_TICK_INTERVAL

    if (tick - (wasInZone and lastInsideCheckTick or lastOutsideCheckTick)) < requiredInterval then
        return
    end

    if wasInZone then
        lastInsideCheckTick = tick
    else
        lastOutsideCheckTick = tick
    end

    local zoneResult = zone.Update()

    if zoneResult.inZone then
        if zoneResult.changed then
            -- Immediately synchronize overlays & HUD on zone entry.
            lastInsideCheckTick = tick
        end
        detectors.Tick(nowSeconds)
        world_overlay.Sync()
        hud.Refresh()

        if state.dirtyProgress and (tick - lastAutosaveTick) >= AUTOSAVE_INTERVAL_TICKS then
            lastAutosaveTick = tick
            storage.SaveProgress()
        end
    else
        if zoneResult.changed then
            if state.dirtyProgress then
                storage.SaveProgress()
            end
            world_overlay.DestroyAll()
        end
        if constants.DEBUG_DISCOVERY and not constants.ZONE_BOUNDS.verified then
            detectors.DiscoveryTick(nowSeconds)
        end
        hud.SyncVisibility()
        if state.settings.alwaysShowHud then
            hud.Refresh()
        end
    end
end

local function safeInitStep(name, fn)
    local ok, err = xpcall(fn, function(e)
        return (debug and debug.traceback) and debug.traceback(tostring(e), 2) or tostring(e)
    end)
    if not ok then
        local msg = string.format("[ETR ERROR] %s: %s", name, tostring(err))
        if log ~= nil then
            pcall(function()
                log(msg)
            end)
        elseif print ~= nil then
            print(msg)
        end
    end
end

local function syncChatSubscription(shouldEnable)
    if Event == nil or Event.ChatMessage == nil then
        return
    end
    if shouldEnable and not chatSubscribed and Event.ChatMessage.Subscribe then
        safeInitStep("Event.ChatMessage.Subscribe", function()
            Event.ChatMessage.Subscribe(HOOK_CHAT, function(chatEvent)
                if not isShutdown then
                    detectors.OnChatMessage(chatEvent)
                end
            end)
            chatSubscribed = true
        end)
    elseif not shouldEnable and chatSubscribed and Event.ChatMessage.Unsubscribe then
        pcall(function()
            Event.ChatMessage.Unsubscribe(HOOK_CHAT)
        end)
        chatSubscribed = false
    end
end

local function initialize()
    isShutdown = false
    logicSubscribed = false
    varSubscribed = false
    chatSubscribed = false
    permSubscribed = false
    lastOutsideCheckTick = -OUTSIDE_TICK_INTERVAL
    lastInsideCheckTick = -INSIDE_TICK_INTERVAL
    lastScopePollTick = -SCOPE_POLL_INTERVAL
    lastAutosaveTick = 0

    safeInitStep("storage.LoadAll", storage.LoadAll)
    safeInitStep("detectors.Init", detectors.Init)
    safeInitStep("alerts.Init", alerts.Init)
    safeInitStep("settings.Init", settings.Init)
    safeInitStep("world_overlay.Init", world_overlay.Init)
    safeInitStep("hud.Init", hud.Init)

    zone.OnExit(function()
        world_overlay.DestroyAll()
        hud.Refresh()
    end)

    if Event then
        if Event.Logic and Event.Logic.Subscribe then
            safeInitStep("Event.Logic.Subscribe", function()
                Event.Logic.Subscribe(HOOK_LOGIC, onLogicTick)
                logicSubscribed = true
            end)
        end
        if Event.VarTransmit and Event.VarTransmit.Subscribe then
            safeInitStep("Event.VarTransmit.Subscribe", function()
                Event.VarTransmit.Subscribe(HOOK_VAR, function(varEvent)
                    if not isShutdown then
                        detectors.OnVarTransmit(varEvent)
                    end
                end)
                varSubscribed = true
            end)
        end
        if hasChatPermission() then
            syncChatSubscription(true)
        end
        if Event.OptionalPermissionChanged and Event.OptionalPermissionChanged.Subscribe then
            safeInitStep("Event.OptionalPermissionChanged.Subscribe", function()
                Event.OptionalPermissionChanged.Subscribe(HOOK_PERM, function(permEvent)
                    if isShutdown or permEvent == nil then
                        return
                    end
                    local pname = constants.SafeField(permEvent, "permissionName")
                    local enabled = constants.SafeField(permEvent, "enabled") == true
                    if pname == "chatAccess" then
                        syncChatSubscription(enabled)
                    elseif pname == "trackingAccess" then
                        storage.OnTrackingPermissionChanged(enabled)
                    end
                end)
                permSubscribed = true
            end)
        end
    end

    if constants.DEBUG_DISCOVERY then
        local msg = "[ETR] Initialization complete (DEBUG_DISCOVERY=true)"
        if log ~= nil then
            pcall(function()
                log(msg)
            end)
        elseif print ~= nil then
            print(msg)
        end
    end
end

-- Must be declared as a global (non-local) function for RS3 Plugin Hub lifecycle teardown.
function PluginShutdown()
    if isShutdown then
        return
    end
    isShutdown = true

    pcall(storage.Flush)

    if Event then
        if logicSubscribed and Event.Logic and Event.Logic.Unsubscribe then
            pcall(function()
                Event.Logic.Unsubscribe(HOOK_LOGIC)
            end)
        end
        if varSubscribed and Event.VarTransmit and Event.VarTransmit.Unsubscribe then
            pcall(function()
                Event.VarTransmit.Unsubscribe(HOOK_VAR)
            end)
        end
        if chatSubscribed and Event.ChatMessage and Event.ChatMessage.Unsubscribe then
            pcall(function()
                Event.ChatMessage.Unsubscribe(HOOK_CHAT)
            end)
        end
        if permSubscribed and Event.OptionalPermissionChanged and Event.OptionalPermissionChanged.Unsubscribe then
            pcall(function()
                Event.OptionalPermissionChanged.Unsubscribe(HOOK_PERM)
            end)
        end
    end
    logicSubscribed = false
    varSubscribed = false
    chatSubscribed = false
    permSubscribed = false

    pcall(zone.ClearCallbacks)
    pcall(world_overlay.Shutdown)
    pcall(hud.Destroy)
    pcall(settings.Destroy)
    pcall(alerts.Shutdown)
    pcall(state.ClearListeners)
end

initialize()
