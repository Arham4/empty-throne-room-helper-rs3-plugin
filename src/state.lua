-- src/state.lua
-- Centralized reactive state store and lightweight pub/sub event bus.
-- Keeps detectors decoupled from overlays, HUD, audio alerts, and settings UI.

local constants = require("src/constants")

local state = {}

local listeners = {}
local nextListenerId = 0

local function cloneSettings(src)
    local copy = {}
    for k, v in pairs(src) do
        copy[k] = v
    end
    return copy
end

local function makeSkillState()
    return {
        sessionXp = 0,
        sessionStartTime = nil,
        baselineXp = 0,
        varCapXp = nil,
        accruedXp = 0,
        capReached = false,
        lastXpTime = nil,
        lastXpValue = nil,
        lastXpDrop = 0,
        isIdle = false,
        idleAlerted = false,
        recentXpSamples = {}, -- { { t = seconds, xp = totalDelta } }
    }
end

local function makeLettersState()
    local list = {}
    for i, letterDef in ipairs(constants.SENTIENT_LETTERS) do
        list[i] = {
            index = letterDef.index,
            id = letterDef.id,
            short = letterDef.short,
            name = letterDef.name,
            obtained = false,
            handedIn = false,
        }
    end
    return list
end

local function initData()
    state.nowSeconds = 0
    state.trackingNamespace = "default:"
    state.trackingIdResolved = false
    state.dirtyProgress = false

    state.settings = cloneSettings(constants.DEFAULT_SETTINGS)

    state.zone = {
        inZone = false,
        changed = false,
        subArea = "none",
        unverifiedBounds = not constants.ZONE_BOUNDS.verified,
        playerCoord = nil,
    }

    state.activeSkill = "agility"

    state.agility = makeSkillState()
    state.agility.empoweredBikeKey = nil
    state.agility.empoweredBikeLabel = nil
    state.agility.empoweredBikeCoord = nil
    state.agility.bikes = {}
    state.agility.isRiding = false
    state.agility.currentBikeKey = nil
    state.agility.currentBikeCoord = nil
    state.agility.onEmpoweredBike = false
    state.agility.wrongBikeAlerted = false
    state.agility.lastActivityTime = nil

    state.divination = makeSkillState()
    state.divination.empoweredColour = nil
    state.divination.empoweredCrateCoord = nil
    state.divination.crates = {}
    state.divination.rawCrystalsInInv = 0
    state.divination.colouredCrystalsInInv = {
        red = 0,
        blue = 0,
        green = 0,
        yellow = 0,
    }
    state.divination.lastActivityTime = nil

    state.mining = makeSkillState()
    state.mining.activeRockertunityCoords = {}
    state.mining.activeRockertunityKeys = {}
    state.mining.onRock = false
    state.mining.lastActivityTime = nil

    state.letters = makeLettersState()
    state.lettersCollapsed = false
end

initData()

function state.ResetAll()
    initData()
end

function state.Subscribe(eventName, callback)
    if type(eventName) ~= "string" or type(callback) ~= "function" then
        return nil
    end
    if listeners[eventName] == nil then
        listeners[eventName] = {}
    end
    nextListenerId = nextListenerId + 1
    local token = nextListenerId
    listeners[eventName][token] = callback
    return token
end

function state.Unsubscribe(eventName, token)
    if eventName ~= nil and token ~= nil and listeners[eventName] ~= nil then
        listeners[eventName][token] = nil
    end
end

function state.ClearListeners()
    listeners = {}
end

function state.Emit(eventName, payload)
    local bucket = listeners[eventName]
    if bucket == nil then
        return
    end
    local snapshot = {}
    for _, cb in pairs(bucket) do
        snapshot[#snapshot + 1] = cb
    end
    for _, cb in ipairs(snapshot) do
        cb(payload, eventName)
    end
end

function state.GetSkillState(skillKey)
    if skillKey == "agility" then
        return state.agility
    elseif skillKey == "divination" then
        return state.divination
    elseif skillKey == "mining" then
        return state.mining
    end
    return nil
end

function state.RecordXpGain(skillKey, deltaXp, nowSeconds)
    local sk = state.GetSkillState(skillKey)
    if sk == nil or deltaXp == nil or deltaXp <= 0 then
        return
    end
    local now = nowSeconds or state.nowSeconds or 0
    if sk.sessionStartTime == nil then
        sk.sessionStartTime = now
    end
    sk.sessionXp = sk.sessionXp + deltaXp
    sk.lastXpDrop = deltaXp
    sk.lastXpTime = now
    sk.lastActivityTime = now
    sk.isIdle = false
    sk.idleAlerted = false

    sk.recentXpSamples[#sk.recentXpSamples + 1] = { t = now, xp = deltaXp }

    -- Retain a 5-minute rolling window for responsive XP/hr without losing short pauses.
    local cutoff = now - 300
    local writeIdx = 1
    for readIdx = 1, #sk.recentXpSamples do
        local sample = sk.recentXpSamples[readIdx]
        if sample.t >= cutoff then
            sk.recentXpSamples[writeIdx] = sample
            writeIdx = writeIdx + 1
        end
    end
    for idx = writeIdx, #sk.recentXpSamples do
        sk.recentXpSamples[idx] = nil
    end

    state.RecomputeAccruedXp(skillKey)
end

function state.RecomputeAccruedXp(skillKey)
    local sk = state.GetSkillState(skillKey)
    if sk == nil then
        return
    end
    if sk.varCapXp ~= nil then
        sk.accruedXp = constants.Clamp(sk.varCapXp, 0, constants.XP_CAP)
    else
        sk.accruedXp = constants.Clamp((sk.baselineXp or 0) + (sk.sessionXp or 0), 0, constants.XP_CAP)
    end
    if skillKey == "agility" or skillKey == "divination" then
        if sk.accruedXp >= constants.XP_CAP then
            sk.capReached = true
        end
    end
end

function state.SetBaselineXp(skillKey, baselineXp)
    local sk = state.GetSkillState(skillKey)
    if sk == nil then
        return
    end
    local cleaned = math.max(0, math.min(constants.XP_CAP, tonumber(baselineXp) or 0))
    sk.baselineXp = cleaned
    if cleaned < constants.XP_CAP and sk.varCapXp == nil and sk.sessionXp == 0 then
        sk.capReached = false
    end
    state.RecomputeAccruedXp(skillKey)
    state.dirtyProgress = true
    state.Emit("STATE_UPDATED", { reason = "baseline", skill = skillKey })
end

function state.ResetSession(nowSeconds)
    local now = nowSeconds or state.nowSeconds or 0
    for _, key in ipairs({ "agility", "divination", "mining" }) do
        local sk = state.GetSkillState(key)
        -- Preserve accrued baseline by rolling current session XP into baseline before clearing session.
        if sk.varCapXp == nil and sk.sessionXp > 0 then
            sk.baselineXp = constants.Clamp((sk.baselineXp or 0) + sk.sessionXp, 0, constants.XP_CAP)
            state.dirtyProgress = true
        end
        sk.sessionXp = 0
        sk.sessionStartTime = now
        sk.lastXpDrop = 0
        sk.recentXpSamples = {}
        state.RecomputeAccruedXp(key)
    end
    state.Emit("SESSION_RESET", { time = now })
    state.Emit("STATE_UPDATED", { reason = "session_reset" })
end

function state.GetMetrics(skillKey)
    local sk = state.GetSkillState(skillKey)
    if sk == nil then
        return {
            sessionXp = 0,
            xpPerHour = 0,
            accruedXp = 0,
            remainingXp = constants.XP_CAP,
            progressRatio = 0,
            etaSeconds = nil,
            capReached = false,
        }
    end

    local now = state.nowSeconds or 0
    local xpPerHour = 0

    -- Prefer rolling window once at least 6 seconds of samples exist; fall back to session elapsed.
    local samples = sk.recentXpSamples
    if #samples >= 2 then
        local span = math.max(10, now - samples[1].t)
        local sum = 0
        for i = 1, #samples do
            sum = sum + samples[i].xp
        end
        xpPerHour = (sum / span) * 3600
    elseif sk.sessionXp > 0 and sk.sessionStartTime ~= nil then
        local elapsed = math.max(5, now - sk.sessionStartTime)
        xpPerHour = (sk.sessionXp / elapsed) * 3600
    end

    local accrued = sk.accruedXp or 0
    local remaining = math.max(0, constants.XP_CAP - accrued)
    local ratio = constants.Clamp(accrued / constants.XP_CAP, 0, 1)
    local etaSeconds = nil
    if xpPerHour > 1 and remaining > 0 then
        etaSeconds = (remaining / xpPerHour) * 3600
    elseif remaining <= 0 then
        etaSeconds = 0
    end

    return {
        sessionXp = sk.sessionXp or 0,
        xpPerHour = xpPerHour,
        accruedXp = accrued,
        remainingXp = remaining,
        progressRatio = ratio,
        etaSeconds = etaSeconds,
        capReached = sk.capReached == true,
    }
end

function state.SetLetterStatus(index, obtained, handedIn)
    local entry = state.letters[index]
    if entry == nil then
        return false
    end
    local prevObtained = entry.obtained
    local prevHandedIn = entry.handedIn
    if obtained ~= nil then
        entry.obtained = obtained == true
    end
    if handedIn ~= nil then
        entry.handedIn = handedIn == true
        if entry.handedIn then
            entry.obtained = true
        end
    end
    if entry.obtained ~= prevObtained or entry.handedIn ~= prevHandedIn then
        state.dirtyProgress = true
        state.Emit("LETTERS_CHANGED", { index = index, entry = entry })
        state.Emit("STATE_UPDATED", { reason = "letters" })
        return true
    end
    return false
end

function state.CycleLetterStatus(index)
    local entry = state.letters[index]
    if entry == nil then
        return
    end
    if not entry.obtained and not entry.handedIn then
        state.SetLetterStatus(index, true, false)
    elseif entry.obtained and not entry.handedIn then
        state.SetLetterStatus(index, true, true)
    else
        state.SetLetterStatus(index, false, false)
    end
end

return state
