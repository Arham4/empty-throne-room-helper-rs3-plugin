-- src/world_overlay.lua
-- Manages 3D world-space tile outlines and elevated beacon rings via ShapeData & ShapeList.
-- Geometries are registered once at startup; ShapeEntity instances are created lazily
-- and updated ONLY on state/setting transitions (never per-frame), and destroyed cleanly
-- on zone exit and PluginShutdown().

local constants = require("src/constants")
local state = require("src/state")

local world_overlay = {}

local ENTITY_NAMES = {
    primaryTile = "etr_primary_tile",
    primaryBeacon = "etr_primary_beacon",
    warningTile = "etr_warning_tile",
    warningBeacon = "etr_warning_beacon",
    mining1 = "etr_mining_rock_1",
    mining2 = "etr_mining_rock_2",
    mining3 = "etr_mining_rock_3",
    mining4 = "etr_mining_rock_4",
    miningBeacon1 = "etr_mining_beacon_1",
    miningBeacon2 = "etr_mining_beacon_2",
    miningBeacon3 = "etr_mining_beacon_3",
    miningBeacon4 = "etr_mining_beacon_4",
    invCrateRed = "etr_inv_crate_red",
    invCrateBlue = "etr_inv_crate_blue",
    invCrateGreen = "etr_inv_crate_green",
    invCrateYellow = "etr_inv_crate_yellow",
}

local INV_CRATE_ENTITIES = {
    red = ENTITY_NAMES.invCrateRed,
    blue = ENTITY_NAMES.invCrateBlue,
    green = ENTITY_NAMES.invCrateGreen,
    yellow = ENTITY_NAMES.invCrateYellow,
}

local MINING_ENTITY_POOL = {
    { tile = ENTITY_NAMES.mining1, beacon = ENTITY_NAMES.miningBeacon1 },
    { tile = ENTITY_NAMES.mining2, beacon = ENTITY_NAMES.miningBeacon2 },
    { tile = ENTITY_NAMES.mining3, beacon = ENTITY_NAMES.miningBeacon3 },
    { tile = ENTITY_NAMES.mining4, beacon = ENTITY_NAMES.miningBeacon4 },
}

local COLOUR_VARIANTS = {
    cyan = constants.OVERLAY_COLOURS.empoweredTarget,
    green = constants.OVERLAY_COLOURS.empoweredActive,
    red = constants.OVERLAY_COLOURS.warningWrongNode,
    gold = constants.OVERLAY_COLOURS.miningRockertunity,
    crate_red = {
        rgba32 = constants.DIVINATION_CRATES.red.rgba32,
        fillRgba32 = 0xF5474736,
    },
    crate_blue = {
        rgba32 = constants.DIVINATION_CRATES.blue.rgba32,
        fillRgba32 = 0x3DADFF36,
    },
    crate_green = {
        rgba32 = constants.DIVINATION_CRATES.green.rgba32,
        fillRgba32 = 0x42E67036,
    },
    crate_yellow = {
        rgba32 = constants.DIVINATION_CRATES.yellow.rgba32,
        fillRgba32 = 0xFFD93336,
    },
}

local listenerTokens = {}
local entityCache = {} -- name -> { shapeName = ..., coord = ..., ignoreDepth = ... }
local shapesRegistered = false

local function makeVec3(x, y, z)
    if Vector3 and Vector3.new then
        return Vector3.new(x, y, z)
    end
    return { x = x, y = y, z = z }
end

local function buildTileOutlineShape(lineRgba32, fillRgba32)
    local shape = ShapeData.new()
    -- Slight vertical offset (+14 fine units) prevents z-fighting with floor tiles.
    local y = 14
    local outer = 248
    local inner = 214
    shape.positions = {
        makeVec3(-outer, y, -outer), -- 0
        makeVec3(outer, y, -outer),  -- 1
        makeVec3(outer, y, outer),   -- 2
        makeVec3(-outer, y, outer),  -- 3
        makeVec3(-inner, y, -inner), -- 4
        makeVec3(inner, y, -inner),  -- 5
        makeVec3(inner, y, inner),   -- 6
        makeVec3(-inner, y, inner),  -- 7
    }
    shape.rgba = {
        lineRgba32, lineRgba32, lineRgba32, lineRgba32,
        fillRgba32, fillRgba32, fillRgba32, fillRgba32,
    }
    shape.lines = {
        0, 1, 1, 2, 2, 3, 3, 0,
        4, 5, 5, 6, 6, 7, 7, 4,
    }
    shape.tris = {
        4, 5, 6,
        4, 6, 7,
    }
    return shape
end

local function buildBeaconRingShape(lineRgba32)
    local shape = ShapeData.new()
    local yLow = 1280
    local yHigh = 1480
    local r = 195
    local diag = 138
    shape.positions = {
        makeVec3(0, yLow, -r),      -- 0
        makeVec3(diag, yLow, -diag),-- 1
        makeVec3(r, yLow, 0),       -- 2
        makeVec3(diag, yLow, diag), -- 3
        makeVec3(0, yLow, r),       -- 4
        makeVec3(-diag, yLow, diag),-- 5
        makeVec3(-r, yLow, 0),      -- 6
        makeVec3(-diag, yLow, -diag),-- 7
        makeVec3(0, yHigh, 0),      -- 8 top apex
    }
    shape.rgba = {
        lineRgba32, lineRgba32, lineRgba32, lineRgba32,
        lineRgba32, lineRgba32, lineRgba32, lineRgba32,
        lineRgba32,
    }
    shape.lines = {
        0, 1, 1, 2, 2, 3, 3, 0,
        4, 5, 5, 6, 6, 7, 7, 0,
        0, 8, 2, 8, 4, 8, 6, 8,
    }
    return shape
end

-- Distinct ground-only diamond marker for crates whose crystals are in backpack
-- (contrasts with the full square + elevated beacon used for the empowered crate).
local function buildInvDiamondShape(lineRgba32, fillRgba32)
    local shape = ShapeData.new()
    local y = 20
    local outer = 205
    local inner = 155
    shape.positions = {
        makeVec3(0, y, -outer),     -- 0
        makeVec3(outer, y, 0),      -- 1
        makeVec3(0, y, outer),      -- 2
        makeVec3(-outer, y, 0),     -- 3
        makeVec3(0, y, -inner),     -- 4
        makeVec3(inner, y, 0),      -- 5
        makeVec3(0, y, inner),      -- 6
        makeVec3(-inner, y, 0),     -- 7
    }
    shape.rgba = {
        lineRgba32, lineRgba32, lineRgba32, lineRgba32,
        fillRgba32, fillRgba32, fillRgba32, fillRgba32,
    }
    shape.lines = {
        0, 1, 1, 2, 2, 3, 3, 0,
        4, 5, 5, 6, 6, 7, 7, 4,
    }
    shape.tris = {
        4, 5, 6,
        4, 6, 7,
    }
    return shape
end

local function isShapeRegistered(name)
    if ShapeData == nil or ShapeData.IsRegistered == nil then
        return false
    end
    local ok, reg = pcall(function()
        return ShapeData.IsRegistered(name)
    end)
    return ok and reg == true
end

local function registerShapeVariants()
    if ShapeData == nil or ShapeData.new == nil or ShapeData.Register == nil then
        return
    end
    for key, spec in pairs(COLOUR_VARIANTS) do
        local tileName = "etr_tile_outline_" .. key
        if not isShapeRegistered(tileName) then
            pcall(function()
                ShapeData.Register(tileName, buildTileOutlineShape(spec.rgba32, spec.fillRgba32))
            end)
        end

        local beaconName = "etr_beacon_ring_" .. key
        if not isShapeRegistered(beaconName) then
            pcall(function()
                ShapeData.Register(beaconName, buildBeaconRingShape(spec.rgba32))
            end)
        end

        if string.sub(key, 1, 6) == "crate_" then
            local diamondName = "etr_inv_diamond_" .. key
            if not isShapeRegistered(diamondName) then
                pcall(function()
                    ShapeData.Register(diamondName, buildInvDiamondShape(spec.rgba32, spec.fillRgba32))
                end)
            end
        end
    end
    shapesRegistered = true
end

local function getOrCreateEntity(name)
    if ShapeList == nil then
        return nil
    end
    local entity = nil
    if ShapeList.GetEntity then
        local okGet, existing = pcall(function()
            return ShapeList.GetEntity(name)
        end)
        if okGet and existing ~= nil then
            entity = existing
        end
    end
    if entity == nil and ShapeList.CreateEntity then
        local okCreate, created = pcall(function()
            return ShapeList.CreateEntity(name)
        end)
        if okCreate then
            entity = created
        end
    end
    return entity
end

local function destroyEntityByName(name)
    entityCache[name] = nil
    if ShapeList == nil then
        return
    end
    if ShapeList.GetEntity then
        local okGet, ent = pcall(function()
            return ShapeList.GetEntity(name)
        end)
        if okGet and ent ~= nil then
            pcall(function()
                if ent.Destroy then
                    ent:Destroy()
                elseif ShapeList.DestroyEntity then
                    ShapeList.DestroyEntity(ent)
                end
            end)
        end
    end
end

local function isWorldAvailable()
    if Player and Player.IsAvailable then
        local ok, avail = pcall(function()
            return Player.IsAvailable()
        end)
        return ok and avail == true
    end
    return true
end

local function applyMarker(name, shapeName, coordGrid, alignMode)
    if coordGrid == nil or not state.settings.showWorldOverlays or not state.zone.inZone then
        if entityCache[name] ~= nil then
            destroyEntityByName(name)
        end
        return
    end

    if not shapesRegistered then
        registerShapeVariants()
    end

    local entity = getOrCreateEntity(name)
    if entity == nil then
        return
    end

    local prev = entityCache[name] or {}
    local ignoreDepth = state.settings.overlaysAlwaysOnTop == true

    if prev.shapeName ~= shapeName then
        if entity.SetShapeDataName then
            pcall(function()
                entity:SetShapeDataName(shapeName)
            end)
        end
        prev.shapeName = shapeName
    end

    if not constants.CoordsEqual(prev.coord, coordGrid) then
        pcall(function()
            entity.coordGrid = coordGrid
        end)
        local l, wx, wz = constants.CoordToWorld(coordGrid)
        prev.coord = { level = l, worldX = wx, worldZ = wz }
    end

    if prev.ignoreDepth ~= ignoreDepth then
        pcall(function()
            entity.ignoreDepth = ignoreDepth
        end)
        prev.ignoreDepth = ignoreDepth
    end

    if alignMode ~= nil and prev.alignMode ~= alignMode then
        pcall(function()
            entity.alignType = alignMode
        end)
        prev.alignMode = alignMode
    end

    pcall(function()
        entity.visible = true
    end)
    entityCache[name] = prev
end

function world_overlay.Sync()
    if not state.zone.inZone or not state.settings.showWorldOverlays or not isWorldAvailable() then
        world_overlay.DestroyAll()
        return
    end

    local modelAlign = ShapeEntityAlignType and ShapeEntityAlignType.MODEL or 2
    local noneAlign = ShapeEntityAlignType and ShapeEntityAlignType.NONE or 0

    local activeSkill = state.activeSkill
    local primaryCoord = nil
    local primaryVariant = nil
    local warningCoord = nil

    if activeSkill == "agility" and state.settings.enableAgility then
        local ag = state.agility
        if ag.empoweredBikeCoord ~= nil then
            primaryCoord = ag.empoweredBikeCoord
            primaryVariant = ag.onEmpoweredBike and "green" or "cyan"
        end
        if ag.isRiding and not ag.onEmpoweredBike and ag.currentBikeCoord ~= nil then
            warningCoord = ag.currentBikeCoord
        end
    elseif activeSkill == "divination" and state.settings.enableDivination then
        local div = state.divination
        if div.empoweredColour ~= nil and div.empoweredCrateCoord ~= nil then
            primaryCoord = div.empoweredCrateCoord
            primaryVariant = "crate_" .. div.empoweredColour
        end
    end

    if primaryCoord ~= nil and primaryVariant ~= nil then
        applyMarker(ENTITY_NAMES.primaryTile, "etr_tile_outline_" .. primaryVariant, primaryCoord, modelAlign)
        applyMarker(ENTITY_NAMES.primaryBeacon, "etr_beacon_ring_" .. primaryVariant, primaryCoord, noneAlign)
    else
        destroyEntityByName(ENTITY_NAMES.primaryTile)
        destroyEntityByName(ENTITY_NAMES.primaryBeacon)
    end

    if warningCoord ~= nil then
        applyMarker(ENTITY_NAMES.warningTile, "etr_tile_outline_red", warningCoord, modelAlign)
        applyMarker(ENTITY_NAMES.warningBeacon, "etr_beacon_ring_red", warningCoord, noneAlign)
    else
        destroyEntityByName(ENTITY_NAMES.warningTile)
        destroyEntityByName(ENTITY_NAMES.warningBeacon)
    end

    -- Inventory crystal deposit markers (ground-only diamonds for non-empowered crates held in bag)
    local divActive = (activeSkill == "divination" and state.settings.enableDivination)
    for _, colourKey in ipairs(constants.DIVINATION_COLOUR_ORDER) do
        local invEntityName = INV_CRATE_ENTITIES[colourKey]
        if invEntityName ~= nil then
            local count = divActive and (state.divination.colouredCrystalsInInv[colourKey] or 0) or 0
            local crateCoord = divActive and state.divination.crates[colourKey] or nil
            if divActive and count > 0 and colourKey ~= state.divination.empoweredColour and crateCoord ~= nil then
                applyMarker(invEntityName, "etr_inv_diamond_crate_" .. colourKey, crateCoord, modelAlign)
            else
                destroyEntityByName(invEntityName)
            end
        end
    end

    -- Mining Rockertunity markers (tile outline + elevated gold beacon)
    local rockCoords = (state.settings.enableMining and state.zone.subArea == "mining")
        and state.mining.activeRockertunityCoords or {}
    for idx, pair in ipairs(MINING_ENTITY_POOL) do
        local coord = rockCoords[idx]
        if coord ~= nil then
            applyMarker(pair.tile, "etr_tile_outline_gold", coord, modelAlign)
            applyMarker(pair.beacon, "etr_beacon_ring_gold", coord, noneAlign)
        else
            destroyEntityByName(pair.tile)
            destroyEntityByName(pair.beacon)
        end
    end
end

function world_overlay.DestroyAll()
    if next(entityCache) == nil then
        return
    end
    if not isWorldAvailable() then
        entityCache = {}
        return
    end
    local names = {}
    for name, _ in pairs(entityCache) do
        names[#names + 1] = name
    end
    for _, name in ipairs(names) do
        destroyEntityByName(name)
    end
    entityCache = {}
end

function world_overlay.Init()
    world_overlay.Shutdown()

    local events = {
        "ZONE_ENTERED",
        "ZONE_EXITED",
        "SUBAREA_CHANGED",
        "AGILITY_STATE_CHANGED",
        "DIVINATION_STATE_CHANGED",
        "MINING_STATE_CHANGED",
        "SETTINGS_CHANGED",
    }
    for _, evName in ipairs(events) do
        local token = state.Subscribe(evName, function()
            if evName == "ZONE_EXITED" then
                world_overlay.DestroyAll()
            else
                world_overlay.Sync()
            end
        end)
        if token ~= nil then
            listenerTokens[#listenerTokens + 1] = { event = evName, token = token }
        end
    end
end

function world_overlay.Shutdown()
    for _, sub in ipairs(listenerTokens) do
        state.Unsubscribe(sub.event, sub.token)
    end
    listenerTokens = {}
    world_overlay.DestroyAll()
end

return world_overlay
