-- src/detectors.lua
-- Pure game-state detection layer for Agility (Manual Auto-cycles), Divination
-- (Senntisten Crystals), Mining (Dark Animica rockertunity), 800k XP cap tracking,
-- and Sentient Letters lore drops. Updates state.lua and emits transition events
-- without touching UI or 3D rendering directly.

local constants = require("src/constants")
local state = require("src/state")
local storage = require("src/storage")

local detectors = {}

-- Precomputed O(1) ID lookup sets built from constants.lua
local bikeParentSet = {}
local bikeNormalSet = {}
local bikeEmpoweredSet = {}
local crateConfigToColour = {}
local crateParentSet = {}
local miningParentSet = {}
local rockertunityConfigSet = {}
local varWhitelist = {}

local lastDiscoveryLogAt = -math.huge

local function rebuildLookupSets()
    bikeParentSet = constants.BuildIdSet(constants.BIKE_LOCS.parentConfigIDs)
    bikeNormalSet = constants.BuildIdSet(constants.BIKE_LOCS.normalConfigIDs)
    bikeEmpoweredSet = constants.BuildIdSet(constants.BIKE_LOCS.empoweredConfigIDs)

    crateConfigToColour = {}
    crateParentSet = {}
    for colourKey, crateDef in pairs(constants.DIVINATION_CRATES) do
        for _, cid in ipairs(crateDef.empoweredConfigIDs or {}) do
            crateConfigToColour[cid] = { colour = colourKey, empowered = true }
        end
        for _, cid in ipairs(crateDef.normalConfigIDs or {}) do
            crateConfigToColour[cid] = { colour = colourKey, empowered = false }
        end
        for _, pid in ipairs(crateDef.parentConfigIDs or {}) do
            crateParentSet[pid] = colourKey
        end
    end

    miningParentSet = constants.BuildIdSet(constants.MINING_LOCS.parentConfigIDs)
    rockertunityConfigSet = constants.BuildIdSet(constants.MINING_LOCS.rockertunityConfigIDs)

    varWhitelist = {}
    for varKey, varDesc in pairs(constants.VARS) do
        if type(varDesc) == "table" then
            if varDesc.id ~= nil then
                varWhitelist[varDesc.id] = varKey
            end
            if varDesc.name ~= nil then
                varWhitelist[varDesc.name] = varKey
            end
        end
    end
end

local function approxEqual(a, b, tol)
    if a == nil or b == nil then
        return false
    end
    return math.abs(a - b) <= (tol or 0.25)
end

local function getLocalPlayer()
    if Player and Player.IsAvailable then
        local okAvail, avail = pcall(function()
            return Player.IsAvailable()
        end)
        if not okAvail or not avail then
            return nil
        end
    end
    local p = nil
    if PlayerList and PlayerList.Self then
        local ok, res = pcall(function()
            return PlayerList.Self()
        end)
        if ok then
            p = res
        end
    end
    if p == nil and Player and Player.GetEntity then
        local ok, res = pcall(function()
            return Player.GetEntity()
        end)
        if ok then
            p = res
        end
    end
    if p ~= nil and p.isValid then
        return p
    end
    return nil
end

local function readSkillXp(skillEnum)
    if Player == nil or Player.IsAvailable == nil or not Player.IsAvailable() then
        return nil
    end
    if skillEnum == nil then
        return nil
    end
    local fn = Player.GetXPCapped or Player.GetXPUncapped
    if fn == nil then
        return nil
    end
    local ok, xp = pcall(function()
        return fn(skillEnum)
    end)
    if ok and type(xp) == "number" then
        return xp
    end
    return nil
end

local function readVarDescriptor(varDesc)
    if type(varDesc) ~= "table" or var == nil then
        return nil
    end
    local domainTbl = nil
    if varDesc.domain == "VarPlayer" then
        domainTbl = var.VarPlayer
    elseif varDesc.domain == "VarClient" then
        domainTbl = var.VarClient
    end
    if domainTbl == nil then
        return nil
    end
    local proxy = nil
    if varDesc.name ~= nil then
        proxy = constants.SafeField(domainTbl, varDesc.name)
    end
    if proxy == nil and varDesc.id ~= nil and domainTbl.FromID ~= nil then
        local ok, res = pcall(function()
            return domainTbl.FromID(varDesc.id)
        end)
        if ok then
            proxy = res
        end
    end
    if proxy ~= nil then
        local okVal, val = pcall(function()
            return proxy.value
        end)
        if okVal then
            return val
        end
    end
    return nil
end

local function queryNearbyLocs(centerCoord, range, fallbackName)
    if LocList == nil then
        return {}
    end
    if centerCoord ~= nil and LocList.Filter ~= nil then
        local cg = constants.CoordFromWorld(centerCoord.level or 0, centerCoord.worldX, centerCoord.worldZ)
        if cg ~= nil then
            local ok, res = pcall(function()
                return LocList.Filter({
                    coordGrid = cg,
                    range = range or 18,
                })
            end)
            if ok and type(res) == "table" then
                return res
            end
        end
    end
    if fallbackName ~= nil and LocList.ByName ~= nil then
        local ok, res = pcall(function()
            return LocList.ByName(fallbackName)
        end)
        if ok and type(res) == "table" then
            return res
        end
    end
    if LocList.All ~= nil then
        local ok, res = pcall(function()
            return LocList.All()
        end)
        if ok and type(res) == "table" then
            return res
        end
    end
    return {}
end

local function resolveBikeLabel(coordGrid)
    if coordGrid == nil then
        return "Unknown Bike"
    end
    for _, node in ipairs(constants.BIKE_LOCS.nodes) do
        if node.coord ~= nil and constants.CoordsEqual(coordGrid, node.coord) then
            return node.label or node.key or "Manual Auto-cycle"
        end
    end
    local _, wx, wz = constants.CoordToWorld(coordGrid)
    if wx ~= nil and wz ~= nil then
        return string.format("Bike (%d, %d)", wx, wz)
    end
    return "Manual Auto-cycle"
end

local function syncCapVars()
    local pairsToCheck = {
        { skill = "agility", varDesc = constants.VARS.agilityCapXp },
        { skill = "divination", varDesc = constants.VARS.divinationCapXp },
        { skill = "mining", varDesc = constants.VARS.miningCapXp },
    }
    for _, item in ipairs(pairsToCheck) do
        if item.varDesc ~= nil then
            local val = readVarDescriptor(item.varDesc)
            if type(val) == "number" then
                local scale = item.varDesc.scale or 1
                local sk = state.GetSkillState(item.skill)
                sk.varCapXp = val / scale
                state.RecomputeAccruedXp(item.skill)
            end
        end
    end
end

-- ============================================================================
-- Agility Detector (Manual Auto-cycles)
-- ============================================================================
local function tickAgility(now, playerEntity)
    if not state.settings.enableAgility then
        return
    end

    local ag = state.agility
    local prevEmpoweredKey = ag.empoweredBikeKey
    local prevRiding = ag.isRiding
    local prevOnEmpowered = ag.onEmpoweredBike
    local prevIdle = ag.isIdle

    -- 1. Check Agility XP drops
    local agiEnum = SkillType and SkillType.AGILITY or nil
    local curXp = readSkillXp(agiEnum)
    local gainedEmpoweredTick = false
    local gainedNormalTick = false

    if curXp ~= nil then
        if ag.lastXpValue ~= nil and curXp > ag.lastXpValue then
            local delta = curXp - ag.lastXpValue
            state.RecordXpGain("agility", delta, now)
            state.dirtyProgress = true
            local rates = constants.SKILL_XP_RATES.agility
            if approxEqual(delta, rates.empowered, rates.tolerance) or delta >= (rates.empowered * 0.9) then
                gainedEmpoweredTick = true
            elseif approxEqual(delta, rates.normal, rates.tolerance) then
                gainedNormalTick = true
            end
        end
        ag.lastXpValue = curXp
    end

    -- 2. Scan nearby Manual Auto-cycles in the Agility area
    local locs = queryNearbyLocs(
        constants.BIKE_LOCS.searchCenterCoord,
        constants.BIKE_LOCS.searchRange,
        constants.BIKE_LOCS.displayName
    )

    local foundBikes = {}
    local seenBikeKeys = {}
    local empoweredCoord = nil
    local empoweredKey = nil
    local empoweredLabel = nil

    for _, loc in ipairs(locs) do
        if loc ~= nil and loc.isValid then
            local cid = constants.SafeField(loc, "configID")
            local pid = constants.SafeField(loc, "parentConfigID")
            local name = constants.SafeField(loc, "displayName")
            local lowerName = name and string.lower(tostring(name)) or ""
            local isEmpoweredName = string.find(lowerName, "(empowered)", 1, true) ~= nil
            local isBike = bikeParentSet[pid] or bikeNormalSet[cid] or bikeEmpoweredSet[cid]
                or (lowerName ~= "" and string.find(lowerName, "manual auto-cycle", 1, true) ~= nil)
            if isBike and loc.coordGrid ~= nil then
                local key = constants.CoordKey(loc.coordGrid)
                local label = resolveBikeLabel(loc.coordGrid)
                local isEmpowered = (bikeEmpoweredSet[cid] == true) or isEmpoweredName
                local existingIdx = key and seenBikeKeys[key] or nil
                if existingIdx == nil then
                    local idx = #foundBikes + 1
                    if key ~= nil then
                        seenBikeKeys[key] = idx
                    end
                    foundBikes[idx] = {
                        key = key,
                        label = label,
                        coordGrid = loc.coordGrid,
                        configID = cid,
                        parentConfigID = pid,
                        isEmpowered = isEmpowered,
                    }
                elseif isEmpowered then
                    foundBikes[existingIdx].isEmpowered = true
                    foundBikes[existingIdx].configID = cid
                end
                if isEmpowered then
                    empoweredCoord = loc.coordGrid
                    empoweredKey = key
                    empoweredLabel = label
                end
            end
        end
    end

    -- Fallback: check verified VarPlayer / VarClient if configured
    if empoweredKey == nil and constants.VARS.agilityEmpowered ~= nil then
        local varVal = readVarDescriptor(constants.VARS.agilityEmpowered)
        if varVal ~= nil then
            for idx, node in ipairs(constants.BIKE_LOCS.nodes) do
                if node.varValue == varVal or idx == varVal then
                    if node.coord ~= nil then
                        empoweredCoord = constants.CoordFromWorld(
                            node.coord.level or 0,
                            node.coord.worldX,
                            node.coord.worldZ
                        )
                        empoweredKey = constants.CoordKey(empoweredCoord)
                        empoweredLabel = node.label or node.key
                    end
                    break
                end
            end
        end
    end

    ag.bikes = foundBikes
    if empoweredKey ~= nil then
        ag.empoweredBikeKey = empoweredKey
        ag.empoweredBikeCoord = empoweredCoord
        ag.empoweredBikeLabel = empoweredLabel
    end

    -- 3. Determine whether the local player is riding a bike
    local playerCoord = (playerEntity ~= nil and playerEntity.isValid) and playerEntity.coordGrid or nil
    local nearestBike = nil
    local nearestDist = math.huge

    if playerCoord ~= nil then
        for _, bike in ipairs(foundBikes) do
            local dist = constants.CoordDistanceChebyshev(playerCoord, bike.coordGrid)
            if dist < nearestDist then
                nearestDist = dist
                nearestBike = bike
            end
        end
    end

    local isMoving = false
    if playerEntity ~= nil and playerEntity.isValid then
        local routeEnd = constants.SafeField(playerEntity, "routeEnd")
        if routeEnd ~= nil and playerEntity.coordGrid ~= nil then
            isMoving = not constants.CoordsEqual(playerEntity.coordGrid, routeEnd)
        else
            local route = constants.SafeField(playerEntity, "route")
            if type(route) == "table" then
                isMoving = #route > 1
            end
        end
    end

    local recentXpActive = ag.lastXpTime ~= nil and (now - ag.lastXpTime) <= 4.0
    local onBikeTile = nearestBike ~= nil and nearestDist <= 2 and not isMoving

    if recentXpActive and onBikeTile then
        ag.isRiding = true
        ag.currentBikeCoord = nearestBike.coordGrid
        ag.currentBikeKey = nearestBike.key
        ag.lastActivityTime = now
    else
        ag.isRiding = false
        ag.currentBikeCoord = nil
        ag.currentBikeKey = nil
    end

    -- If player received a 38.2 XP tick while standing on a known bike and configID wasn't mapped yet,
    -- surface that current observed bike without predicting future states.
    if gainedEmpoweredTick and ag.empoweredBikeCoord == nil and nearestBike ~= nil and nearestDist <= 1 then
        ag.empoweredBikeCoord = nearestBike.coordGrid
        ag.empoweredBikeKey = nearestBike.key
        ag.empoweredBikeLabel = nearestBike.label
    end

    if ag.isRiding and ag.empoweredBikeCoord ~= nil and ag.currentBikeCoord ~= nil then
        ag.onEmpoweredBike = constants.CoordsEqual(ag.currentBikeCoord, ag.empoweredBikeCoord)
    elseif ag.isRiding and gainedEmpoweredTick then
        ag.onEmpoweredBike = true
    elseif ag.isRiding and gainedNormalTick then
        ag.onEmpoweredBike = false
    else
        ag.onEmpoweredBike = false
    end

    -- 4. Idle & cap checks
    local idleThreshold = tonumber(state.settings.idleThresholdSeconds) or 8
    local inAgilityArea = (state.zone.subArea == "agility")
    if inAgilityArea and not ag.capReached and ag.lastActivityTime ~= nil then
        if not ag.isRiding and (now - ag.lastActivityTime) >= idleThreshold then
            ag.isIdle = true
        else
            ag.isIdle = false
        end
    else
        ag.isIdle = false
    end

    -- 5. Emit state transition events cleanly
    local changed = false
    local empoweredRotated = false

    if ag.empoweredBikeKey ~= prevEmpoweredKey and ag.empoweredBikeKey ~= nil then
        ag.wrongBikeAlerted = false
        changed = true
        if prevEmpoweredKey ~= nil and inAgilityArea then
            empoweredRotated = true
            state.Emit("EMPOWERED_BIKE_CHANGED", {
                key = ag.empoweredBikeKey,
                label = ag.empoweredBikeLabel,
                coordGrid = ag.empoweredBikeCoord,
            })
        end
    end

    if ag.isRiding and ag.empoweredBikeCoord ~= nil and not ag.onEmpoweredBike then
        if not empoweredRotated and not ag.wrongBikeAlerted then
            ag.wrongBikeAlerted = true
            state.Emit("RIDING_WRONG_BIKE", {
                currentBikeKey = ag.currentBikeKey,
                empoweredBikeKey = ag.empoweredBikeKey,
                empoweredBikeLabel = ag.empoweredBikeLabel,
            })
        end
    else
        ag.wrongBikeAlerted = false
    end

    if ag.isIdle and not prevIdle then
        if not ag.idleAlerted then
            ag.idleAlerted = true
            state.Emit("AGILITY_IDLE", { idleSeconds = now - ag.lastActivityTime })
        end
    end

    if ag.accruedXp >= constants.XP_CAP and not ag.capReached then
        ag.capReached = true
        state.dirtyProgress = true
        changed = true
        state.Emit("AGILITY_CAP_REACHED", { accruedXp = ag.accruedXp })
    end

    if changed or ag.isRiding ~= prevRiding or ag.onEmpoweredBike ~= prevOnEmpowered or ag.isIdle ~= prevIdle then
        state.Emit("AGILITY_STATE_CHANGED", ag)
    end
end

-- ============================================================================
-- Divination Detector (Senntisten Crystals)
-- ============================================================================
local function scanInventoryCrystals()
    local rawCount = 0
    local colouredCounts = { red = 0, blue = 0, green = 0, yellow = 0 }

    local invEnum = (id and id.Inv and id.Inv.INV) or (config and config.Inv and config.Inv.INV)
    if Inventory == nil or Inventory.Find == nil or invEnum == nil then
        return rawCount, colouredCounts
    end

    local okInv, inv = pcall(function()
        return Inventory.Find(invEnum)
    end)
    if not okInv or inv == nil or not inv.isValid or inv.GetSlots == nil then
        return rawCount, colouredCounts
    end

    local okSlots, slots = pcall(function()
        return inv:GetSlots()
    end)
    if not okSlots or type(slots) ~= "table" then
        return rawCount, colouredCounts
    end

    for _, slot in pairs(slots) do
        local obj = constants.SafeField(slot, "obj")
        if obj ~= nil then
            local count = tonumber(constants.SafeField(slot, "count")) or 1
            local objId = constants.SafeField(obj, "id")
            local rawName = constants.SafeField(obj, "name")
            local objName = rawName and string.lower(tostring(rawName)) or ""

            if count > 0 then
                if (constants.DIVINATION_LOCS.rawCrystal.objID ~= nil and objId == constants.DIVINATION_LOCS.rawCrystal.objID)
                    or objName == "senntisten crystal" then
                    rawCount = rawCount + count
                else
                    for colourKey, crateDef in pairs(constants.DIVINATION_CRATES) do
                        if (crateDef.objID ~= nil and objId == crateDef.objID)
                            or objName == string.lower(crateDef.crystalName) then
                            colouredCounts[colourKey] = colouredCounts[colourKey] + count
                            break
                        end
                    end
                end
            end
        end
    end

    return rawCount, colouredCounts
end

local function tickDivination(now)
    if not state.settings.enableDivination then
        return
    end

    local div = state.divination
    local prevColour = div.empoweredColour
    local prevIdle = div.isIdle

    -- 1. Check Divination XP drops
    local divEnum = SkillType and SkillType.DIVINATION or nil
    local curXp = readSkillXp(divEnum)
    if curXp ~= nil then
        if div.lastXpValue ~= nil and curXp > div.lastXpValue then
            local delta = curXp - div.lastXpValue
            state.RecordXpGain("divination", delta, now)
            state.dirtyProgress = true
        end
        div.lastXpValue = curXp
    end

    -- 2. Inventory crystal scan
    local prevInv = div.colouredCrystalsInInv or {}
    local newRaw, newColoured = scanInventoryCrystals()
    local invPresenceChanged = false
    for _, cKey in ipairs(constants.DIVINATION_COLOUR_ORDER) do
        local hadPrev = (prevInv[cKey] or 0) > 0
        local hasNow = (newColoured[cKey] or 0) > 0
        if hadPrev ~= hasNow then
            invPresenceChanged = true
            break
        end
    end
    div.rawCrystalsInInv = newRaw
    div.colouredCrystalsInInv = newColoured

    -- 3. Locate crates and detect empowered crate config or var
    local locs = queryNearbyLocs(
        constants.DIVINATION_LOCS.searchCenterCoord,
        constants.DIVINATION_LOCS.searchRange,
        nil
    )

    local crateCoords = {}
    local empoweredFromLoc = nil

    for _, loc in ipairs(locs) do
        if loc ~= nil and loc.isValid and loc.coordGrid ~= nil then
            local cid = constants.SafeField(loc, "configID")
            local pid = constants.SafeField(loc, "parentConfigID")
            local rawName = constants.SafeField(loc, "displayName")
            local lname = rawName and string.lower(tostring(rawName)) or ""

            local cfgMatch = crateConfigToColour[cid]
            local colourKey = cfgMatch and cfgMatch.colour or crateParentSet[pid]
            local isEmpoweredName = string.find(lname, "(empowered)", 1, true) ~= nil

            if colourKey == nil then
                for key, crateDef in pairs(constants.DIVINATION_CRATES) do
                    local baseCrate = string.lower(crateDef.crateName)
                    if lname == baseCrate or lname == (baseCrate .. " (empowered)") then
                        colourKey = key
                        break
                    end
                end
            end

            if colourKey ~= nil then
                crateCoords[colourKey] = loc.coordGrid
                if (cfgMatch and cfgMatch.empowered) or isEmpoweredName then
                    empoweredFromLoc = colourKey
                end
            end
        end
    end

    -- Fallback to static Phase 0 crate coords if not currently in LocList result
    for key, crateDef in pairs(constants.DIVINATION_CRATES) do
        if crateCoords[key] == nil and crateDef.coord ~= nil then
            crateCoords[key] = constants.CoordFromWorld(
                crateDef.coord.level or 0,
                crateDef.coord.worldX,
                crateDef.coord.worldZ
            )
        end
    end
    div.crates = crateCoords

    local empoweredFromVar = nil
    if constants.VARS.divinationEmpowered ~= nil then
        local varVal = readVarDescriptor(constants.VARS.divinationEmpowered)
        if varVal ~= nil then
            for key, crateDef in pairs(constants.DIVINATION_CRATES) do
                if crateDef.varValue == varVal then
                    empoweredFromVar = key
                    break
                end
            end
        end
    end

    local resolvedColour = empoweredFromVar or empoweredFromLoc
    if resolvedColour ~= nil then
        div.empoweredColour = resolvedColour
        div.empoweredCrateCoord = crateCoords[resolvedColour]
    elseif div.empoweredColour ~= nil and crateCoords[div.empoweredColour] ~= nil then
        div.empoweredCrateCoord = crateCoords[div.empoweredColour]
    end

    -- 4. Idle & cap checks
    local idleThreshold = tonumber(state.settings.idleThresholdSeconds) or 8
    local inDivArea = (state.zone.subArea == "divination")
    if inDivArea and not div.capReached and div.lastActivityTime ~= nil then
        if (now - div.lastActivityTime) >= idleThreshold then
            div.isIdle = true
        else
            div.isIdle = false
        end
    else
        div.isIdle = false
    end

    local changed = false
    if div.empoweredColour ~= prevColour and div.empoweredColour ~= nil then
        changed = true
        if prevColour ~= nil and inDivArea then
            state.Emit("EMPOWERED_CRYSTAL_CHANGED", {
                colour = div.empoweredColour,
                crateCoord = div.empoweredCrateCoord,
            })
        end
    end

    if div.isIdle and not prevIdle then
        if not div.idleAlerted then
            div.idleAlerted = true
            state.Emit("DIVINATION_IDLE", { idleSeconds = now - div.lastActivityTime })
        end
    end

    if div.accruedXp >= constants.XP_CAP and not div.capReached then
        div.capReached = true
        state.dirtyProgress = true
        changed = true
        state.Emit("DIVINATION_CAP_REACHED", { accruedXp = div.accruedXp })
    end

    if changed or invPresenceChanged or div.isIdle ~= prevIdle then
        state.Emit("DIVINATION_STATE_CHANGED", div)
    end
end

-- ============================================================================
-- Mining Detector (Dark Animica - Optional Module)
-- ============================================================================
local function tickMining(now)
    if not state.settings.enableMining then
        if #state.mining.activeRockertunityCoords > 0 then
            state.mining.activeRockertunityCoords = {}
            state.mining.activeRockertunityKeys = {}
            state.Emit("MINING_STATE_CHANGED", state.mining)
        end
        return
    end

    if state.zone.subArea ~= "mining" then
        return
    end

    local minState = state.mining
    local prevIdle = minState.isIdle

    local miningEnum = SkillType and SkillType.MINING or nil
    local curXp = readSkillXp(miningEnum)
    if curXp ~= nil then
        if minState.lastXpValue ~= nil and curXp > minState.lastXpValue then
            local delta = curXp - minState.lastXpValue
            state.RecordXpGain("mining", delta, now)
        end
        minState.lastXpValue = curXp
    end

    local locs = queryNearbyLocs(
        constants.MINING_LOCS.searchCenterCoord,
        constants.MINING_LOCS.searchRange,
        nil
    )

    local rockCoords = {}
    local newRockertunities = {}
    local newKeys = {}

    for _, loc in ipairs(locs) do
        if loc ~= nil and loc.isValid and loc.coordGrid ~= nil then
            local cid = loc.configID
            local pid = loc.parentConfigID
            local lname = loc.displayName and string.lower(loc.displayName) or ""

            if miningParentSet[pid] or lname == string.lower(constants.MINING_LOCS.displayName) then
                rockCoords[#rockCoords + 1] = loc.coordGrid
            end

            local isRockertunity = rockertunityConfigSet[cid] == true
            if not isRockertunity then
                for _, rName in ipairs(constants.MINING_LOCS.rockertunityNames) do
                    if string.find(lname, string.lower(rName), 1, true) ~= nil then
                        isRockertunity = true
                        break
                    end
                end
            end

            if isRockertunity then
                local ckey = constants.CoordKey(loc.coordGrid)
                if ckey ~= nil and not newKeys[ckey] then
                    newKeys[ckey] = true
                    newRockertunities[#newRockertunities + 1] = loc.coordGrid
                end
            end
        end
    end

    -- Detect newly spawned rockertunity compared to previous scan
    local spawned = false
    for ckey, _ in pairs(newKeys) do
        if not minState.activeRockertunityKeys[ckey] then
            spawned = true
            break
        end
    end

    local listChanged = spawned
    if not listChanged then
        for ckey, _ in pairs(minState.activeRockertunityKeys) do
            if not newKeys[ckey] then
                listChanged = true
                break
            end
        end
    end

    minState.activeRockertunityCoords = newRockertunities
    minState.activeRockertunityKeys = newKeys

    local idleThreshold = tonumber(state.settings.idleThresholdSeconds) or 8
    if minState.lastActivityTime ~= nil and (now - minState.lastActivityTime) >= idleThreshold then
        minState.isIdle = true
    else
        minState.isIdle = false
    end

    if spawned then
        state.Emit("ROCKERTUNITY_SPAWNED", { coords = newRockertunities })
    end
    if minState.isIdle and not prevIdle and not minState.idleAlerted then
        minState.idleAlerted = true
        state.Emit("MINING_IDLE", { idleSeconds = now - minState.lastActivityTime })
    end
    if listChanged or minState.isIdle ~= prevIdle then
        state.Emit("MINING_STATE_CHANGED", minState)
    end
end

-- ============================================================================
-- Phase 0 Discovery Helper (Active ONLY when constants.DEBUG_DISCOVERY == true)
-- ============================================================================
local function emitDiscovery(msg)
    if log ~= nil then
        pcall(function()
            log(msg)
        end)
    elseif print ~= nil then
        print(msg)
    end
end

local function runDiscoverySnapshot(now, playerEntity)
    if not constants.DEBUG_DISCOVERY then
        return
    end
    if playerEntity == nil or not playerEntity.isValid then
        return
    end
    if (now - lastDiscoveryLogAt) < 3.0 then
        return
    end
    lastDiscoveryLogAt = now

    local playerCoord = nil
    if playerEntity ~= nil and playerEntity.isValid and playerEntity.coordGrid ~= nil then
        playerCoord = playerEntity.coordGrid
        local l, wx, wz = constants.CoordToWorld(playerCoord)
        emitDiscovery(string.format(
            "[ETR DISCOVERY] Player CoordGrid level=%s world=(%s,%s)",
            tostring(l), tostring(wx), tostring(wz)
        ))
    end

    local allLocs = nil
    if LocList ~= nil then
        if playerCoord ~= nil and LocList.Filter ~= nil then
            local ok, res = pcall(function()
                return LocList.Filter({ coordGrid = playerCoord, range = 32 })
            end)
            if ok and type(res) == "table" then
                allLocs = res
            end
        end
        if allLocs == nil and LocList.All ~= nil then
            local ok, res = pcall(function()
                return LocList.All()
            end)
            if ok and type(res) == "table" then
                allLocs = res
            end
        end
    end

    if type(allLocs) == "table" then
        for _, loc in ipairs(allLocs) do
            if loc ~= nil and loc.isValid then
                local dName = constants.SafeField(loc, "displayName")
                if dName ~= nil then
                    local lower = string.lower(tostring(dName))
                    if string.find(lower, "cycle", 1, true)
                        or string.find(lower, "crystal", 1, true)
                        or string.find(lower, "animica", 1, true)
                        or string.find(lower, "refinatrix", 1, true)
                        or string.find(lower, "rockertunity", 1, true) then
                        local _, lx, lz = constants.CoordToWorld(loc.coordGrid)
                        emitDiscovery(string.format(
                            "[ETR DISCOVERY] Loc name='%s' configID=%s parentConfigID=%s world=(%s,%s)",
                            tostring(dName),
                            tostring(constants.SafeField(loc, "configID")),
                            tostring(constants.SafeField(loc, "parentConfigID")),
                            tostring(lx),
                            tostring(lz)
                        ))
                    end
                end
            end
        end
    end
end

-- ============================================================================
-- Public API
-- ============================================================================

function detectors.Init()
    rebuildLookupSets()
    lastDiscoveryLogAt = -math.huge

    -- Snapshot initial skill XP baselines if already logged in so the first XP tick counts immediately.
    if SkillType then
        state.agility.lastXpValue = readSkillXp(SkillType.AGILITY)
        state.divination.lastXpValue = readSkillXp(SkillType.DIVINATION)
        state.mining.lastXpValue = readSkillXp(SkillType.MINING)
    end
end

function detectors.DiscoveryTick(nowSeconds)
    if not constants.DEBUG_DISCOVERY then
        return
    end
    local now = nowSeconds or state.nowSeconds or 0
    local playerEntity = getLocalPlayer()
    runDiscoverySnapshot(now, playerEntity)
end

function detectors.Tick(nowSeconds)
    local now = nowSeconds or state.nowSeconds or 0
    local playerEntity = getLocalPlayer()

    if constants.DEBUG_DISCOVERY then
        runDiscoverySnapshot(now, playerEntity)
    end

    if not state.zone.inZone then
        return
    end

    syncCapVars()
    tickAgility(now, playerEntity)
    tickDivination(now)
    tickMining(now)

    state.Emit("STATE_UPDATED", { reason = "tick" })
end

function detectors.OnVarTransmit(varTransmitEvent)
    if varTransmitEvent == nil then
        return
    end
    local v = constants.SafeField(varTransmitEvent, "var")
    if v == nil then
        return
    end
    local varId = constants.SafeField(v, "id") or constants.SafeField(v, "ID") or constants.SafeField(v, "configID")
    local varName = constants.SafeField(v, "configName") or constants.SafeField(v, "name")

    if constants.DEBUG_DISCOVERY and (state.zone.inZone or not constants.ZONE_BOUNDS.verified) then
        emitDiscovery(string.format(
            "[ETR DISCOVERY VarTransmit] name=%s id=%s old=%s new=%s",
            tostring(varName),
            tostring(varId),
            tostring(constants.SafeField(varTransmitEvent, "oldValue")),
            tostring(constants.SafeField(varTransmitEvent, "newValue"))
        ))
    end

    -- O(1) whitelist check before doing any logic
    local mappedKey = (varId ~= nil and varWhitelist[varId]) or (varName ~= nil and varWhitelist[varName])
    if mappedKey == nil then
        return
    end

    if not state.zone.inZone then
        return
    end

    if mappedKey == "agilityEmpowered" then
        tickAgility(state.nowSeconds, getLocalPlayer())
    elseif mappedKey == "divinationEmpowered" then
        tickDivination(state.nowSeconds)
    elseif mappedKey == "agilityCapXp" or mappedKey == "divinationCapXp" or mappedKey == "miningCapXp" then
        syncCapVars()
    end
    state.Emit("STATE_UPDATED", { reason = "var", key = mappedKey })
end

local function isSystemChatType(chatType)
    if chatType == nil or ChatType == nil then
        return true
    end
    if chatType == ChatType.PUBLIC
        or chatType == ChatType.PRIVATE_INCOMING
        or chatType == ChatType.PRIVATE_OUTGOING
        or chatType == ChatType.FRIEND_CHAT then
        return false
    end
    return true
end

function detectors.OnChatMessage(chatMessageEvent)
    -- Never mutate chatMessageEvent.chatMessage; read-only inspection only.
    if chatMessageEvent == nil or type(chatMessageEvent.chatMessage) ~= "string" then
        return
    end
    if not isSystemChatType(chatMessageEvent.chatType) then
        return
    end

    local stripped = string.gsub(chatMessageEvent.chatMessage, "<[^>]+>", "")
    local msg = string.lower(stripped)

    if not state.zone.inZone then
        return
    end

    -- 1. Sentient Letters drop & hand-in detection
    local letterMatched = false
    for _, letterDef in ipairs(constants.SENTIENT_LETTERS) do
        for _, pat in ipairs(letterDef.patterns) do
            if string.find(msg, pat, 1, true) ~= nil then
                if string.find(msg, "celia", 1, true) ~= nil
                    or string.find(msg, "hand", 1, true) ~= nil
                    or string.find(msg, "translat", 1, true) ~= nil then
                    state.SetLetterStatus(letterDef.index, true, true)
                else
                    state.SetLetterStatus(letterDef.index, true, nil)
                end
                letterMatched = true
                break
            end
        end
    end

    if not letterMatched and string.find(msg, "celia diggory", 1, true) ~= nil
        and (string.find(msg, "letter", 1, true) ~= nil or string.find(msg, "scroll", 1, true) ~= nil) then
        for _, entry in ipairs(state.letters) do
            if entry.obtained and not entry.handedIn then
                state.SetLetterStatus(entry.index, true, true)
            end
        end
        letterMatched = true
    end

    if letterMatched then
        storage.SaveProgress()
    end

    -- 2. 800,000 XP cap notice detection
    if string.find(msg, "800,000", 1, true) ~= nil
        or string.find(msg, "empty throne room", 1, true) ~= nil
        or string.find(msg, "no more experience", 1, true) ~= nil
        or string.find(msg, "no more agility", 1, true) ~= nil
        or string.find(msg, "no more divination", 1, true) ~= nil then
        if string.find(msg, "agility", 1, true) ~= nil or string.find(msg, "cycle", 1, true) ~= nil then
            state.agility.capReached = true
            state.agility.accruedXp = constants.XP_CAP
            state.dirtyProgress = true
            storage.SaveProgress()
            state.Emit("AGILITY_CAP_REACHED", { accruedXp = constants.XP_CAP })
            state.Emit("STATE_UPDATED", { reason = "chat_cap" })
        elseif string.find(msg, "divination", 1, true) ~= nil or string.find(msg, "crystal", 1, true) ~= nil then
            state.divination.capReached = true
            state.divination.accruedXp = constants.XP_CAP
            state.dirtyProgress = true
            storage.SaveProgress()
            state.Emit("DIVINATION_CAP_REACHED", { accruedXp = constants.XP_CAP })
            state.Emit("STATE_UPDATED", { reason = "chat_cap" })
        end
    end

    -- 3. Empowered crystal announcement detection (if emitted in chat)
    if string.find(msg, "empowered", 1, true) ~= nil and string.find(msg, "crystal", 1, true) ~= nil then
        for _, colourKey in ipairs(constants.DIVINATION_COLOUR_ORDER) do
            if string.find(msg, colourKey, 1, true) ~= nil then
                if state.divination.empoweredColour ~= colourKey then
                    state.divination.empoweredColour = colourKey
                    state.divination.empoweredCrateCoord = state.divination.crates[colourKey]
                    state.Emit("EMPOWERED_CRYSTAL_CHANGED", {
                        colour = colourKey,
                        crateCoord = state.divination.empoweredCrateCoord,
                    })
                    state.Emit("DIVINATION_STATE_CHANGED", state.divination)
                    state.Emit("STATE_UPDATED", { reason = "chat_empowered" })
                end
                break
            end
        end
    end
end

return detectors
