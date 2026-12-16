-- src/zone.lua
-- Determines whether the local PlayerEntity is inside The Empty Throne Room
-- and resolves the current sub-area using verified CoordGrid bounds.
-- Performs zero LocList scans so out-of-zone polling remains near-zero overhead.

local constants = require("src/constants")
local state = require("src/state")

local zone = {}

local onEnterCallbacks = {}
local onExitCallbacks = {}

local function pointInBox(level, x, z, box)
    if box == nil or box.minX == nil or box.maxX == nil or box.minZ == nil or box.maxZ == nil then
        return false
    end
    if box.level ~= nil and box.level ~= level then
        return false
    end
    return x >= box.minX and x <= box.maxX and z >= box.minZ and z <= box.maxZ
end

local function fireCallbacks(list, result)
    for _, cb in ipairs(list) do
        cb(result)
    end
end

function zone.OnEnter(callback)
    if type(callback) == "function" then
        onEnterCallbacks[#onEnterCallbacks + 1] = callback
    end
end

function zone.OnExit(callback)
    if type(callback) == "function" then
        onExitCallbacks[#onExitCallbacks + 1] = callback
    end
end

function zone.ClearCallbacks()
    onEnterCallbacks = {}
    onExitCallbacks = {}
end

function zone.GetLocalPlayer()
    if Player and Player.IsAvailable then
        local okAvail, avail = pcall(function()
            return Player.IsAvailable()
        end)
        if not okAvail or not avail then
            return nil
        end
    end
    local playerEntity = nil
    if PlayerList and PlayerList.Self then
        local ok, res = pcall(function()
            return PlayerList.Self()
        end)
        if ok then
            playerEntity = res
        end
    end
    if playerEntity == nil and Player and Player.GetEntity then
        local ok, res = pcall(function()
            return Player.GetEntity()
        end)
        if ok then
            playerEntity = res
        end
    end
    if playerEntity ~= nil and playerEntity.isValid then
        return playerEntity
    end
    return nil
end

function zone.GetPlayerCoord()
    local playerEntity = zone.GetLocalPlayer()
    if playerEntity == nil then
        return nil
    end
    local cg = playerEntity.coordGrid
    if cg == nil then
        return nil
    end
    return cg
end

function zone.EvaluateCoord(coordGrid)
    local bounds = constants.ZONE_BOUNDS
    if bounds == nil or not bounds.verified then
        return false, "none", true
    end
    if coordGrid == nil then
        return false, "none", false
    end

    local level, wx, wz = constants.CoordToWorld(coordGrid)
    if level == nil or wx == nil or wz == nil then
        return false, "none", false
    end

    local subAreas = bounds.subAreas or {}
    local subArea = "none"
    if pointInBox(level, wx, wz, subAreas.agility) then
        subArea = "agility"
    elseif pointInBox(level, wx, wz, subAreas.divination) then
        subArea = "divination"
    elseif pointInBox(level, wx, wz, subAreas.mining) then
        subArea = "mining"
    end

    local inZone = subArea ~= "none"
    if not inZone and bounds.floors then
        if pointInBox(level, wx, wz, bounds.floors.ground) or pointInBox(level, wx, wz, bounds.floors.lower) then
            inZone = true
        end
    end

    return inZone, subArea, false
end

function zone.Update()
    local prevInZone = state.zone.inZone == true
    local prevSubArea = state.zone.subArea or "none"

    local cg = zone.GetPlayerCoord()
    local inZone, subArea, unverified = zone.EvaluateCoord(cg)
    local changed = (inZone ~= prevInZone)

    state.zone.inZone = inZone
    state.zone.changed = changed
    state.zone.subArea = subArea
    state.zone.unverifiedBounds = unverified
    if cg ~= nil then
        local l, wx, wz = constants.CoordToWorld(cg)
        state.zone.playerCoord = { level = l, worldX = wx, worldZ = wz }
    else
        state.zone.playerCoord = nil
    end

    if subArea == "agility" and state.settings.enableAgility then
        state.activeSkill = "agility"
    elseif subArea == "divination" and state.settings.enableDivination then
        state.activeSkill = "divination"
    elseif subArea == "mining" and state.settings.enableMining then
        state.activeSkill = "mining"
    elseif not inZone then
        -- Keep last selected skill metric readable when previewing HUD outside zone.
        if state.activeSkill == nil or state.activeSkill == "none" then
            state.activeSkill = "agility"
        end
    end

    local result = {
        inZone = inZone,
        changed = changed,
        subArea = subArea,
        previousSubArea = prevSubArea,
        unverifiedBounds = unverified,
    }

    if changed then
        if inZone then
            fireCallbacks(onEnterCallbacks, result)
            state.Emit("ZONE_ENTERED", result)
        else
            fireCallbacks(onExitCallbacks, result)
            state.Emit("ZONE_EXITED", result)
        end
    elseif prevSubArea ~= subArea then
        state.Emit("SUBAREA_CHANGED", result)
    end

    return result
end

return zone
