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
        tolerance = 0.3,
    },
    divination = {
        normal = 1.9,
        empowered = 19.8,
        tolerance = 0.3,
    },
}

-- ============================================================================
-- Phase 0 Verified World Constants (DO NOT GUESS OR FABRICATE VALUES)
-- Populate these fields from in-game Beta discovery (!listlocs, coordinate
-- readout, VarTransmit logging / !getvar) and flip verified = true.
-- ============================================================================

constants.ZONE_BOUNDS = {
    verified = false,
    -- Supported floor definitions: { level = <0..3>, minX = <int>, maxX = <int>, minZ = <int>, maxZ = <int> }
    floors = {
        ground = {
            name = "Entrance / Agility & Divination Floor",
            level = nil,
            minX = nil,
            maxX = nil,
            minZ = nil,
            maxZ = nil,
        },
        lower = {
            name = "Lower Mining Floor",
            level = nil,
            minX = nil,
            maxX = nil,
            minZ = nil,
            maxZ = nil,
        },
    },
    subAreas = {
        divination = {
            level = nil,
            minX = nil,
            maxX = nil,
            minZ = nil,
            maxZ = nil,
        },
        agility = {
            level = nil,
            minX = nil,
            maxX = nil,
            minZ = nil,
            maxZ = nil,
        },
        mining = {
            level = nil,
            minX = nil,
            maxX = nil,
            minZ = nil,
            maxZ = nil,
        },
    },
}

-- Manual Auto-cycles (6 bikes near the Refinatrix machine).
constants.BIKE_LOCS = {
    displayName = "Manual auto-cycle",
    searchCenterCoord = nil, -- e.g., { level = 0, worldX = ..., worldZ = ... }
    searchRange = 18,
    parentConfigIDs = {},    -- MultiLoc parentConfigID(s) verified in Phase 0
    normalConfigIDs = {},    -- Normal state configID(s) verified in Phase 0
    empoweredConfigIDs = {}, -- Empowered state configID(s) verified in Phase 0
    empoweredSpotAnimIDs = {},
    -- Ordered list of bike descriptors from Phase 0:
    -- { key = "bike_nw", label = "NW Bike", coord = { level = 0, worldX = ..., worldZ = ... }, parentConfigID = nil }
    nodes = {},
}

-- Divination storage bin & Senntisten crystal crates.
constants.DIVINATION_LOCS = {
    storageBin = {
        displayName = "Crystal storage bin",
        configID = nil,
        parentConfigID = nil,
        coord = nil,
    },
    rawCrystal = {
        displayName = "Senntisten crystal",
        objID = nil,
    },
    searchCenterCoord = nil,
    searchRange = 20,
}

constants.DIVINATION_CRATES = {
    red = {
        key = "red",
        displayName = "Red",
        crystalName = "Red crystal",
        crateName = "Red crystal crate",
        varValue = nil,
        objID = nil,
        parentConfigIDs = {},
        normalConfigIDs = {},
        empoweredConfigIDs = {},
        coord = nil,
        rgba = { r = 0.96, g = 0.28, b = 0.28, a = 0.88 },
        rgba32 = 0xF54747E0,
    },
    blue = {
        key = "blue",
        displayName = "Blue",
        crystalName = "Blue crystal",
        crateName = "Blue crystal crate",
        varValue = nil,
        objID = nil,
        parentConfigIDs = {},
        normalConfigIDs = {},
        empoweredConfigIDs = {},
        coord = nil,
        rgba = { r = 0.24, g = 0.68, b = 1.00, a = 0.88 },
        rgba32 = 0x3DADFFE0,
    },
    green = {
        key = "green",
        displayName = "Green",
        crystalName = "Green crystal",
        crateName = "Green crystal crate",
        varValue = nil,
        objID = nil,
        parentConfigIDs = {},
        normalConfigIDs = {},
        empoweredConfigIDs = {},
        coord = nil,
        rgba = { r = 0.26, g = 0.90, b = 0.44, a = 0.88 },
        rgba32 = 0x42E670E0,
    },
    orange = {
        key = "orange",
        displayName = "Orange",
        crystalName = "Orange crystal",
        crateName = "Orange crystal crate",
        varValue = nil,
        objID = nil,
        parentConfigIDs = {},
        normalConfigIDs = {},
        empoweredConfigIDs = {},
        coord = nil,
        rgba = { r = 1.00, g = 0.58, b = 0.14, a = 0.88 },
        rgba32 = 0xFF9424E0,
    },
}

constants.DIVINATION_COLOUR_ORDER = { "red", "blue", "green", "orange" }

-- Dark Animica rocks (4 formations on the lower Mining floor).
constants.MINING_LOCS = {
    displayName = "Dark animica",
    searchCenterCoord = nil,
    searchRange = 20,
    parentConfigIDs = {},
    normalConfigIDs = {},
    rockertunityConfigIDs = {},
    rockertunitySpotAnimIDs = {},
    rockertunityNames = { "Rockertunity" },
    nodes = {},
}

-- VarPlayer / VarClient descriptors verified in Phase 0.
-- Each entry: { domain = "VarPlayer" | "VarClient", id = <int>, name = <string>, scale = <int> }
constants.VARS = {
    agilityEmpowered = nil,
    divinationEmpowered = nil,
    agilityCapXp = nil,
    divinationCapXp = nil,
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
