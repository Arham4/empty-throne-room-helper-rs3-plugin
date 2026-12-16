-- src/constants.lua
-- Immutable configuration constants, Phase 0 discovery placeholders, colour palettes,
-- and pure coordinate/type helpers for the Empty Throne Room Helper plugin.

local constants = {}

-- Phase 0 Beta Discovery flag.
-- Keep false for production/mod.io builds. Set temporarily to true in the RuneScape 3
-- Beta Developer Environment to log CoordGrid bounds, LocList configID/parentConfigID,
-- and VarTransmit transitions inside The Empty Throne Room.
constants.DEBUG_DISCOVERY = false

-- Official Empty Throne Room XP cap per skill (Agility & Divination).
constants.XP_CAP = 800000

-- Client logic loop runs at 50 ticks/second (0.02s per logic tick).
constants.LOGIC_TICKS_PER_SECOND = 50
constants.SCAN_INTERVAL_OUTSIDE_SECONDS = 1.0
constants.SCAN_INTERVAL_INSIDE_SECONDS = 0.6 -- 1 RS3 game tick

-- Known per-action XP drops in The Empty Throne Room.
constants.SKILL_XP_RATES = {
    agility = {
        normal = 3.8,
        empowered = 38.2,
        tolerance = 1.0,
    },
    divination = {
        normal = 1.9,
        empowered = 19.8,
        tolerance = 1.0,
    },
}

-- ============================================================================
-- Phase 0 Verified World Constants (DO NOT GUESS OR FABRICATE VALUES)
-- Populate these fields from in-game Beta discovery (!listlocs, coordinate
-- readout, VarTransmit logging / !getvar) and flip verified = true.
-- ============================================================================

constants.ZONE_BOUNDS = {
    verified = true,
    -- Supported floor definitions: { level = <0..3>, minX = <int>, maxX = <int>, minZ = <int>, maxZ = <int> }
    floors = {
        ground = {
            name = "The Empty Throne Room",
            level = 2,
            minX = 2818,
            maxX = 2884,
            minZ = 12616,
            maxZ = 12658,
        },
        lower = {
            name = "Lower Mining Area",
            level = 2,
            minX = 2865,
            maxX = 2884,
            minZ = 12620,
            maxZ = 12656,
        },
    },
    subAreas = {
        divination = {
            level = 2,
            minX = 2818,
            maxX = 2838,
            minZ = 12620,
            maxZ = 12656,
        },
        agility = {
            level = 2,
            minX = 2839,
            maxX = 2864,
            minZ = 12620,
            maxZ = 12656,
        },
        mining = {
            level = 2,
            minX = 2865,
            maxX = 2884,
            minZ = 12620,
            maxZ = 12656,
        },
    },
}

-- Manual Auto-cycles (6 bikes near the Refinatrix machine).
constants.BIKE_LOCS = {
    displayName = "Manual Auto-cycle",
    empoweredDisplayName = "Manual Auto-cycle (Empowered)",
    searchCenterCoord = { level = 2, worldX = 2850, worldZ = 12637 },
    searchRange = 16,
    parentConfigIDs = { 105568, 9498, 105569 },
    normalConfigIDs = { 105568, 9498 },
    empoweredConfigIDs = { 105569 },
    empoweredSpotAnimIDs = {},
    nodes = {
        { key = "bike_nw", label = "NW Bike", coord = { level = 2, worldX = 2844, worldZ = 12639 }, parentConfigID = 105568 },
        { key = "bike_sw", label = "SW Bike", coord = { level = 2, worldX = 2844, worldZ = 12635 }, parentConfigID = 105568 },
        { key = "bike_n",  label = "N Bike",  coord = { level = 2, worldX = 2850, worldZ = 12639 }, parentConfigID = 9498 },
        { key = "bike_s",  label = "S Bike",  coord = { level = 2, worldX = 2850, worldZ = 12635 }, parentConfigID = 9498 },
        { key = "bike_ne", label = "NE Bike", coord = { level = 2, worldX = 2856, worldZ = 12639 }, parentConfigID = 105568 },
        { key = "bike_se", label = "SE Bike", coord = { level = 2, worldX = 2856, worldZ = 12635 }, parentConfigID = 105568 },
    },
}

-- Divination storage bin & Senntisten crystal crates.
constants.DIVINATION_LOCS = {
    storageBin = {
        displayName = "Crystal storage bin",
        configID = 105570,
        parentConfigID = 105570,
        coord = { level = 2, worldX = 2826, worldZ = 12635 },
    },
    rawCrystal = {
        displayName = "Senntisten crystal",
        objID = 39017,
    },
    searchCenterCoord = { level = 2, worldX = 2824, worldZ = 12637 },
    searchRange = 16,
}

constants.DIVINATION_CRATES = {
    red = {
        key = "red",
        displayName = "Red",
        crystalName = "Red crystal",
        crateName = "Crate of red crystals",
        empoweredCrateName = "Crate of red crystals (Empowered)",
        varValue = nil,
        objID = nil,
        parentConfigIDs = { 105577, 105578 },
        normalConfigIDs = { 105577 },
        empoweredConfigIDs = { 105578 },
        coord = { level = 2, worldX = 2822, worldZ = 12628 },
        rgba = { r = 0.96, g = 0.28, b = 0.28, a = 0.88 },
        rgba32 = 0xF54747E0,
    },
    blue = {
        key = "blue",
        displayName = "Blue",
        crystalName = "Blue crystal",
        crateName = "Crate of blue crystals",
        empoweredCrateName = "Crate of blue crystals (Empowered)",
        varValue = nil,
        objID = nil,
        parentConfigIDs = { 105575, 105576 },
        normalConfigIDs = { 105575 },
        empoweredConfigIDs = { 105576 },
        coord = { level = 2, worldX = 2822, worldZ = 12632 },
        rgba = { r = 0.24, g = 0.68, b = 1.00, a = 0.88 },
        rgba32 = 0x3DADFFE0,
    },
    green = {
        key = "green",
        displayName = "Green",
        crystalName = "Green crystal",
        crateName = "Crate of green crystals",
        empoweredCrateName = "Crate of green crystals (Empowered)",
        varValue = nil,
        objID = nil,
        parentConfigIDs = { 105573, 105574 },
        normalConfigIDs = { 105573 },
        empoweredConfigIDs = { 105574 },
        coord = { level = 2, worldX = 2822, worldZ = 12642 },
        rgba = { r = 0.26, g = 0.90, b = 0.44, a = 0.88 },
        rgba32 = 0x42E670E0,
    },
    yellow = {
        key = "yellow",
        displayName = "Yellow",
        crystalName = "Yellow crystal",
        crateName = "Crate of yellow crystals",
        empoweredCrateName = "Crate of yellow crystals (Empowered)",
        varValue = nil,
        objID = 39019,
        parentConfigIDs = { 105571, 105572 },
        normalConfigIDs = { 105571 },
        empoweredConfigIDs = { 105572 },
        coord = { level = 2, worldX = 2822, worldZ = 12646 },
        rgba = { r = 1.00, g = 0.85, b = 0.20, a = 0.88 },
        rgba32 = 0xFFD933E0,
    },
}

constants.DIVINATION_COLOUR_ORDER = { "red", "blue", "green", "yellow" }

-- Dark Animica rocks (4 formations on the eastern Mining side).
constants.MINING_LOCS = {
    displayName = "Dark animica rock",
    searchCenterCoord = { level = 2, worldX = 2877, worldZ = 12637 },
    searchRange = 14,
    parentConfigIDs = { 113020, 113021, 113022 },
    normalConfigIDs = { 113020, 113021, 113022 },
    rockertunityConfigIDs = {},
    rockertunitySpotAnimIDs = {},
    rockertunityNames = { "Rockertunity" },
    nodes = {
        { key = "animica_1", label = "North Dark Animica", coord = { level = 2, worldX = 2876, worldZ = 12641 }, parentConfigID = 113020 },
        { key = "animica_2", label = "NE Dark Animica",    coord = { level = 2, worldX = 2878, worldZ = 12638 }, parentConfigID = 113021 },
        { key = "animica_3", label = "SE Dark Animica",    coord = { level = 2, worldX = 2878, worldZ = 12637 }, parentConfigID = 113022 },
        { key = "animica_4", label = "South Dark Animica", coord = { level = 2, worldX = 2876, worldZ = 12634 }, parentConfigID = 113022 },
    },
}

-- VarPlayer / VarClient descriptors verified in Phase 0.
-- Each entry: { domain = "VarPlayer" | "VarClient", id = <int>, name = <string>, scale = <int> }
constants.VARS = {
    agilityEmpowered = nil,
    divinationEmpowered = nil,
    agilityCapXp = { domain = "VarPlayer", id = 6622, name = "FOTG2_DIGSITE_VARP1", scale = 1 },
    divinationCapXp = { domain = "VarPlayer", id = 6623, name = "FOTG2_DIGSITE_VARP2", scale = 1 },
    miningCapXp = nil,
    lettersProgress = nil,
}

-- ============================================================================
-- Master Quest Cape: Sentient Letters (strict sequential drop order)
-- ============================================================================
constants.SENTIENT_LETTERS = {
    {
        index = 1,
        id = "madromurt",
        short = "M",
        name = "Letter signed 'Pontifex Madromurt'",
        patterns = { "pontifex madromurt", "madromurt" },
    },
    {
        index = 2,
        id = "nabor",
        short = "N",
        name = "Letter signed 'Pontifex Nabor'",
        patterns = { "pontifex nabor", "nabor" },
    },
    {
        index = 3,
        id = "bilrach",
        short = "B",
        name = "Letter signed 'Pontifex Bilrach'",
        patterns = { "pontifex bilrach", "bilrach" },
    },
    {
        index = 4,
        id = "digsite",
        short = "D",
        name = "Damaged digsite letter",
        patterns = { "damaged digsite letter", "digsite letter" },
    },
}

-- ============================================================================
-- Visual Palettes (ShapeData uses 0xRRGGBBAA; UI components use Vector4 0..1)
-- ============================================================================
constants.OVERLAY_COLOURS = {
    empoweredTarget = {
        key = "cyan",
        rgba = { r = 0.00, g = 0.90, b = 1.00, a = 0.85 },
        rgba32 = 0x00E6FFD9,
        fillRgba32 = 0x00E6FF38,
    },
    empoweredActive = {
        key = "green",
        rgba = { r = 0.24, g = 0.92, b = 0.45, a = 0.82 },
        rgba32 = 0x3DEB73D1,
        fillRgba32 = 0x3DEB7333,
    },
    warningWrongNode = {
        key = "red",
        rgba = { r = 1.00, g = 0.22, b = 0.22, a = 0.88 },
        rgba32 = 0xFF3838E0,
        fillRgba32 = 0xFF383840,
    },
    miningRockertunity = {
        key = "gold",
        rgba = { r = 1.00, g = 0.84, b = 0.18, a = 0.88 },
        rgba32 = 0xFFD62EE0,
        fillRgba32 = 0xFFD62E3D,
    },
}

constants.HUD_COLOURS = {
    bg = { r = 0.07, g = 0.07, b = 0.11, a = 0.86 },
    border = { r = 0.42, g = 0.34, b = 0.65, a = 0.90 },
    headerBg = { r = 0.12, g = 0.10, b = 0.20, a = 0.95 },
    pillBg = { r = 0.20, g = 0.16, b = 0.34, a = 0.95 },
    textPrimary = { r = 0.95, g = 0.96, b = 0.98, a = 1.00 },
    textMuted = { r = 0.68, g = 0.70, b = 0.78, a = 1.00 },
    textCyan = { r = 0.10, g = 0.92, b = 1.00, a = 1.00 },
    textGreen = { r = 0.30, g = 0.92, b = 0.48, a = 1.00 },
    textAmber = { r = 1.00, g = 0.76, b = 0.22, a = 1.00 },
    textRed = { r = 1.00, g = 0.32, b = 0.32, a = 1.00 },
    progressTrack = { r = 0.16, g = 0.16, b = 0.24, a = 0.95 },
    progressFill = { r = 0.00, g = 0.80, b = 0.96, a = 0.95 },
    progressCap = { r = 0.28, g = 0.90, b = 0.46, a = 0.95 },
    letterDone = { r = 0.28, g = 0.85, b = 0.46, a = 0.92 },
    letterObtained = { r = 0.96, g = 0.78, b = 0.20, a = 0.92 },
    letterMissing = { r = 0.22, g = 0.22, b = 0.30, a = 0.90 },
}

-- ============================================================================
-- Default User Preferences
-- ============================================================================
constants.DEFAULT_SETTINGS = {
    enableAgility = true,
    enableDivination = true,
    enableMining = false,
    showWorldOverlays = true,
    overlaysAlwaysOnTop = true,
    showLettersTracker = true,
    enableSoundAlerts = true,
    alertOnEmpoweredSwitch = true,
    alertOnWrongNode = true,
    alertOnIdle = true,
    alertVolume = 50,         -- 0..100 %
    idleThresholdSeconds = 8, -- 4..20 s
    alertCooldownSeconds = 3, -- 1..15 s
    alwaysShowHud = false,
    hudX = 32,
    hudY = 120,
}

-- ============================================================================
-- Pure Helper Utilities
-- ============================================================================

function constants.SafeField(obj, field)
    if obj == nil then
        return nil
    end
    if type(obj) == "table" then
        return obj[field]
    end
    local ok, val = pcall(function()
        return obj[field]
    end)
    if ok then
        return val
    end
    return nil
end

function constants.ToVector4(rgba)
    local r = rgba and rgba.r or 1.0
    local g = rgba and rgba.g or 1.0
    local b = rgba and rgba.b or 1.0
    local a = rgba and rgba.a or 1.0
    if Vector4 and Vector4.new then
        return Vector4.new(r, g, b, a)
    end
    return { r = r, g = g, b = b, a = a }
end

function constants.CoordFromWorld(level, worldX, worldZ)
    if level == nil or worldX == nil or worldZ == nil then
        return nil
    end
    local msX = worldX // 64
    local msZ = worldZ // 64
    local lx = worldX % 64
    local lz = worldZ % 64
    if CoordGrid and CoordGrid.new then
        return CoordGrid.new(level, msX, msZ, lx, lz)
    end
    return {
        level = level,
        x = worldX,
        z = worldZ,
        mapSquareX = msX,
        mapSquareZ = msZ,
        localX = lx,
        localZ = lz,
        worldX = worldX,
        worldZ = worldZ,
    }
end

function constants.CoordToWorld(cg)
    if cg == nil then
        return nil, nil, nil
    end
    local level = constants.SafeField(cg, "level") or 0
    local x = constants.SafeField(cg, "x")
    local z = constants.SafeField(cg, "z")
    if x ~= nil and z ~= nil then
        return level, x, z
    end
    local wx = constants.SafeField(cg, "worldX")
    local wz = constants.SafeField(cg, "worldZ")
    if wx ~= nil and wz ~= nil then
        return level, wx, wz
    end
    local msX = constants.SafeField(cg, "mapSquareX")
    local msZ = constants.SafeField(cg, "mapSquareZ")
    local lx = constants.SafeField(cg, "localX")
    local lz = constants.SafeField(cg, "localZ")
    if msX == nil or msZ == nil or lx == nil or lz == nil then
        return nil, nil, nil
    end
    return level, (msX * 64) + lx, (msZ * 64) + lz
end

function constants.CoordsEqual(a, b)
    if a == nil or b == nil then
        return false
    end
    local al, ax, az = constants.CoordToWorld(a)
    local bl, bx, bz = constants.CoordToWorld(b)
    if al == nil or bl == nil then
        return false
    end
    return al == bl and ax == bx and az == bz
end

function constants.CoordDistanceChebyshev(a, b)
    local al, ax, az = constants.CoordToWorld(a)
    local bl, bx, bz = constants.CoordToWorld(b)
    if al == nil or bl == nil or al ~= bl then
        return math.huge
    end
    return math.max(math.abs(ax - bx), math.abs(az - bz))
end

function constants.CoordKey(cg)
    local l, x, z = constants.CoordToWorld(cg)
    if l == nil then
        return nil
    end
    return string.format("%d:%d:%d", l, x, z)
end

function constants.BuildIdSet(list)
    local set = {}
    if type(list) == "table" then
        for _, idVal in ipairs(list) do
            if idVal ~= nil then
                set[idVal] = true
            end
        end
    end
    return set
end

function constants.Clamp(value, minVal, maxVal)
    if value < minVal then
        return minVal
    end
    if value > maxVal then
        return maxVal
    end
    return value
end

return constants
