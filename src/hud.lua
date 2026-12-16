-- src/hud.lua
-- Dynamic non-intrusive HUD overlay panel anchored to TOPLEVEL_V2__PLUGIN_BUILD_LAYER_TOP.
-- Displays active Throne Room activity, high-contrast empowered status callout,
-- XP/hr + 800k cap progress (bar + RadialProgressOverlay), and collapsible MQC Sentient Letters strip.

local constants = require("src/constants")
local state = require("src/state")
local storage = require("src/storage")

local hud = {}

local PANEL_WIDTH = 292
local PAD_X = 12
local CONTENT_WIDTH = PANEL_WIDTH - (PAD_X * 2)
local HEIGHT_WITH_CAP_AND_LETTERS = 186
local HEIGHT_WITH_CAP_COLLAPSED = 154
local HEIGHT_MINING_WITH_LETTERS = 138
local HEIGHT_MINING_COLLAPSED = 106

local rootLayer = nil
local bgRect = nil
local borderRect = nil
local headerRect = nil
local headerDivider = nil
local titleText = nil
local pillRect = nil
local pillBorder = nil
local pillText = nil
local statusAccent = nil
local primaryText = nil
local secondaryText = nil

local capGroup = nil
local capBarTrack = nil
local capBarBorder = nil
local capBarFill = nil
local capNumbersText = nil
local capPctText = nil
local capEtaText = nil

local lettersGroup = nil
local lettersDivider = nil
local lettersHeaderText = nil
local lettersCollapseBtn = nil
local letterButtons = {}

local listenerTokens = {}

local function getFont(variant)
    if id and id.Font then
        if variant == "bold" and id.Font.MUSEO_SANS_15PT_BOLD then
            return id.Font.MUSEO_SANS_15PT_BOLD
        end
        if variant == "small_bold" then
            return id.Font.MUSEO_SANS_13PT_BOLD or id.Font.MUSEO_SANS_13PT_REGULAR or id.Font.MUSEO_SANS_15PT_BOLD
        end
        if variant == "small" then
            return id.Font.MUSEO_SANS_13PT_REGULAR or id.Font.MUSEO_SANS_15PT_REGULAR
        end
        if id.Font.MUSEO_SANS_15PT_REGULAR then
            return id.Font.MUSEO_SANS_15PT_REGULAR
        end
    end
    if config and config.Font and config.Font.MUSEO_SANS_15PT_REGULAR then
        return config.Font.MUSEO_SANS_15PT_REGULAR
    end
    return nil
end

local function applyFont(textComp, variant)
    local f = getFont(variant)
    if f ~= nil and textComp ~= nil then
        pcall(function()
            textComp.font = f
        end)
    end
end

local function getButtonStyle()
    if id and id.StyleSheet and id.StyleSheet.BUTTON_DEFAULT then
        return id.StyleSheet.BUTTON_DEFAULT
    end
    return nil
end

local function formatNumber(n)
    local rounded = math.floor((tonumber(n) or 0) + 0.5)
    local formatted = tostring(rounded)
    while true do
        local nextStr, k = string.gsub(formatted, "^(-?%d+)(%d%d%d)", "%1,%2")
        formatted = nextStr
        if k == 0 then
            break
        end
    end
    return formatted
end

local function formatXpRate(xpPerHr)
    local v = tonumber(xpPerHr) or 0
    if v >= 1000 then
        return string.format("%.1fk/hr", v / 1000)
    end
    return string.format("%d/hr", math.floor(v + 0.5))
end

local function formatEta(seconds)
    if seconds == nil then
        return "ETA: --"
    end
    if seconds <= 0 then
        return "CAP REACHED"
    end
    local totalMins = math.ceil(seconds / 60)
    local hrs = math.floor(totalMins / 60)
    local mins = totalMins % 60
    if hrs > 0 then
        return string.format("ETA: %dh %02dm", hrs, mins)
    end
    return string.format("ETA: %dm", mins)
end

local function getParentBuildLayer()
    if ui == nil or ui.Interfaces == nil or ui.Interfaces.GetComponent == nil then
        return nil
    end
    if id == nil or id.Component == nil or id.Component.TOPLEVEL_V2__PLUGIN_BUILD_LAYER_TOP == nil then
        return nil
    end
    if ui.Interfaces.GetInterface and id.Interface and id.Interface.TOPLEVEL_V2 then
        local okIf, iface = pcall(function()
            return ui.Interfaces:GetInterface(id.Interface.TOPLEVEL_V2)
        end)
        if not okIf or iface == nil then
            return nil
        end
    end
    local ok, comp = pcall(function()
        return ui.Interfaces:GetComponent(id.Component.TOPLEVEL_V2__PLUGIN_BUILD_LAYER_TOP)
    end)
    if ok then
        return comp
    end
    return nil
end

local function makeText(parent, x, y, w, h, content, rgba, fontVariant, alignMode)
    local t = ui.Text.new(parent)
    t:SetPos(x, y)
    t:SetSize(w, h)
    t.content = content or ""
    t.colour = constants.ToVector4(rgba or constants.HUD_COLOURS.textPrimary)
    pcall(function()
        t.isShadowed = true
    end)
    applyFont(t, fontVariant)
    if alignMode ~= nil and t.AlignTo then
        pcall(function()
            t:AlignTo(alignMode)
        end)
    end
    return t
end

local function makeRect(parent, x, y, w, h, rgba, isFill, thickness)
    local r = ui.Rectangle.new(parent)
    r:SetPos(x, y)
    r:SetSize(w, h)
    r.fill = isFill == true
    if not r.fill then
        r.outlineThickness = thickness or 1
    end
    r.colour = constants.ToVector4(rgba)
    return r
end

local function buildUi()
    if rootLayer ~= nil then
        return true
    end
    local parent = getParentBuildLayer()
    if parent == nil or ui == nil or ui.Layer == nil then
        return false
    end

    rootLayer = ui.Layer.new(parent)
    rootLayer:SetSize(PANEL_WIDTH, HEIGHT_WITH_CAP_AND_LETTERS)
    rootLayer:SetPos(state.settings.hudX or 32, state.settings.hudY or 120)

    if rootLayer.dragConfig ~= nil then
        pcall(function()
            rootLayer.dragConfig.dragDelayTicks = 2
            rootLayer.dragConfig.deadZone = 4
        end)
    end
    if ui.Hook and ui.Hook.ONDRAGCOMPLETE and rootLayer.Subscribe then
        pcall(function()
            rootLayer:Subscribe(ui.Hook.ONDRAGCOMPLETE, "etr_hud_drag_end", function(_, _, endX, endY)
                if type(endX) == "number" and type(endY) == "number" then
                    storage.SaveSetting("hudX", endX)
                    storage.SaveSetting("hudY", endY)
                    rootLayer:SetPos(endX, endY)
                end
            end)
        end)
    end

    bgRect = makeRect(rootLayer, 0, 0, PANEL_WIDTH, HEIGHT_WITH_CAP_AND_LETTERS, constants.HUD_COLOURS.bg, true)
    borderRect = makeRect(rootLayer, 0, 0, PANEL_WIDTH, HEIGHT_WITH_CAP_AND_LETTERS, constants.HUD_COLOURS.border, false, 1)

    -- Header bar
    headerRect = makeRect(rootLayer, 1, 1, PANEL_WIDTH - 2, 28, constants.HUD_COLOURS.headerBg, true)
    headerDivider = makeRect(rootLayer, 1, 29, PANEL_WIDTH - 2, 1, constants.HUD_COLOURS.border, true)
    titleText = makeText(rootLayer, PAD_X, 6, 160, 18, "Empty Throne Room", constants.HUD_COLOURS.textPrimary, "bold")

    pillRect = makeRect(rootLayer, PANEL_WIDTH - 106, 5, 96, 19, constants.HUD_COLOURS.pillBg, true)
    pillBorder = makeRect(rootLayer, PANEL_WIDTH - 106, 5, 96, 19, constants.HUD_COLOURS.border, false, 1)
    local centreAlign = ui.AlignMode and ui.AlignMode.CENTRE or nil
    pillText = makeText(rootLayer, PANEL_WIDTH - 106, 6, 96, 17, "AGILITY", constants.HUD_COLOURS.textCyan, "small_bold", centreAlign)

    -- Primary & secondary callout
    statusAccent = makeRect(rootLayer, PAD_X, 37, 3, 18, constants.HUD_COLOURS.textCyan, true)
    primaryText = makeText(rootLayer, PAD_X + 9, 36, CONTENT_WIDTH - 9, 20, "Idle", constants.HUD_COLOURS.textPrimary, "bold")
    secondaryText = makeText(rootLayer, PAD_X, 58, CONTENT_WIDTH, 16, "Session: +0 XP", constants.HUD_COLOURS.textMuted, "small")

    -- Cap progress section
    capGroup = ui.Layer.new(rootLayer)
    capGroup:SetPos(PAD_X, 78)
    capGroup:SetSize(CONTENT_WIDTH, 48)

    capNumbersText = makeText(capGroup, 0, 0, CONTENT_WIDTH - 58, 16, "0 / 800,000 XP", constants.HUD_COLOURS.textPrimary, "small")
    local rightAlign = ui.AlignMode and ui.AlignMode.RIGHT or nil
    capPctText = makeText(capGroup, CONTENT_WIDTH - 56, 0, 56, 16, "0.0%", constants.HUD_COLOURS.textCyan, "small_bold", rightAlign)
    capBarTrack = makeRect(capGroup, 0, 19, CONTENT_WIDTH, 9, constants.HUD_COLOURS.progressTrack, true)
    capBarFill = makeRect(capGroup, 0, 19, 1, 9, constants.HUD_COLOURS.progressFill, true)
    capBarFill.hidden = true
    capBarBorder = makeRect(capGroup, 0, 19, CONTENT_WIDTH, 9, constants.HUD_COLOURS.border, false, 1)
    capEtaText = makeText(capGroup, 0, 32, CONTENT_WIDTH, 16, "ETA: --", constants.HUD_COLOURS.textMuted, "small")

    -- Sentient Letters collapsible MQC strip
    lettersGroup = ui.Layer.new(rootLayer)
    lettersGroup:SetPos(PAD_X, 130)
    lettersGroup:SetSize(CONTENT_WIDTH, 50)

    lettersDivider = makeRect(lettersGroup, 0, 0, CONTENT_WIDTH, 1, constants.HUD_COLOURS.border, true)
    lettersHeaderText = makeText(lettersGroup, 0, 6, CONTENT_WIDTH - 54, 16, "MQC Sentient Letters (0/4)", constants.HUD_COLOURS.textMuted, "small")

    lettersCollapseBtn = ui.Button.new(lettersGroup)
    lettersCollapseBtn:SetPos(CONTENT_WIDTH - 48, 4)
    lettersCollapseBtn:SetSize(48, 18)
    local btnStyle = getButtonStyle()
    if btnStyle ~= nil then
        lettersCollapseBtn.stylesheetID = btnStyle
    end
    lettersCollapseBtn.label = "Hide"
    if ui.Hook and ui.Hook.ONBUTTONPRESSED then
        lettersCollapseBtn:Subscribe(ui.Hook.ONBUTTONPRESSED, "etr_hud_letters_collapse", function()
            state.lettersCollapsed = not state.lettersCollapsed
            storage.SaveProgress()
            hud.Refresh()
        end)
    end

    letterButtons = {}
    local btnW = 61
    local gap = 8
    for i, letterDef in ipairs(constants.SENTIENT_LETTERS) do
        local bx = (i - 1) * (btnW + gap)
        local btn = ui.Button.new(lettersGroup)
        btn:SetPos(bx, 26)
        btn:SetSize(btnW, 22)
        if btnStyle ~= nil then
            btn.stylesheetID = btnStyle
        end
        btn.label = letterDef.short
        if ui.Hook and ui.Hook.ONBUTTONPRESSED then
            local capturedIndex = i
            btn:Subscribe(ui.Hook.ONBUTTONPRESSED, "etr_hud_letter_" .. letterDef.id, function()
                state.CycleLetterStatus(capturedIndex)
                storage.SaveProgress()
                hud.Refresh()
            end)
        end
        letterButtons[i] = btn
    end

    return true
end

local function computeStatusLine(skill)
    if state.zone.unverifiedBounds then
        return "Phase 0: Verify bounds in constants.lua", constants.HUD_COLOURS.textAmber
    end

    if skill == "agility" then
        local ag = state.agility
        if ag.capReached then
            return "Agility Cap Reached (800,000 XP)", constants.HUD_COLOURS.textGreen
        end
        if ag.isRiding and ag.onEmpoweredBike then
            return "Empowered: " .. (ag.empoweredBikeLabel or "Active Bike"), constants.HUD_COLOURS.textGreen
        end
        if ag.isRiding and not ag.onEmpoweredBike then
            local target = ag.empoweredBikeLabel and (" -> " .. ag.empoweredBikeLabel) or ""
            return "WRONG BIKE!" .. target, constants.HUD_COLOURS.textRed
        end
        if ag.isIdle then
            local target = ag.empoweredBikeLabel and (": " .. ag.empoweredBikeLabel) or ""
            return "IDLE - Ride Empowered" .. target, constants.HUD_COLOURS.textAmber
        end
        if ag.empoweredBikeLabel then
            return "Empowered: " .. ag.empoweredBikeLabel, constants.HUD_COLOURS.textCyan
        end
        return "Agility: Scanning Auto-cycles...", constants.HUD_COLOURS.textMuted
    elseif skill == "divination" then
        local div = state.divination
        if div.capReached then
            return "Divination Cap Reached (800,000 XP)", constants.HUD_COLOURS.textGreen
        end
        if div.isIdle then
            return "IDLE - Transmute / Deposit!", constants.HUD_COLOURS.textAmber
        end
        if div.empoweredColour ~= nil then
            local crate = constants.DIVINATION_CRATES[div.empoweredColour]
            local colourLabel = crate and crate.displayName or div.empoweredColour
            local rgba = crate and crate.rgba or constants.HUD_COLOURS.textCyan
            return "Empowered: " .. colourLabel .. " Crystal", rgba
        end
        return "Divination: Waiting for crystal...", constants.HUD_COLOURS.textMuted
    elseif skill == "mining" then
        local m = state.mining
        local count = #(m.activeRockertunityCoords or {})
        if count > 0 then
            return string.format("ROCKERTUNITY ACTIVE (%d)", count), constants.HUD_COLOURS.textAmber
        end
        if m.isIdle then
            return "IDLE - Mine Dark Animica", constants.HUD_COLOURS.textAmber
        end
        return "Mining Dark Animica", constants.HUD_COLOURS.textCyan
    end

    return "Ready in The Empty Throne Room", constants.HUD_COLOURS.textMuted
end

local function computeSecondaryLine(skill, metrics)
    if skill == "divination" then
        local inv = state.divination
        local cc = inv.colouredCrystalsInInv or {}
        return string.format(
            "Raw:%d | R:%d B:%d G:%d Y:%d | %s",
            inv.rawCrystalsInInv or 0,
            cc.red or 0,
            cc.blue or 0,
            cc.green or 0,
            cc.yellow or 0,
            formatXpRate(metrics.xpPerHour)
        )
    end
    return string.format(
        "Session: +%s XP  |  %s",
        formatNumber(metrics.sessionXp),
        formatXpRate(metrics.xpPerHour)
    )
end

local function isParentInterfaceLoaded()
    if ui == nil or ui.Interfaces == nil then
        return false
    end
    if ui.Interfaces.GetInterface and id and id.Interface and id.Interface.TOPLEVEL_V2 then
        local okIf, iface = pcall(function()
            return ui.Interfaces:GetInterface(id.Interface.TOPLEVEL_V2)
        end)
        return okIf and iface ~= nil
    end
    return getParentBuildLayer() ~= nil
end

function hud.SyncPosition()
    if rootLayer ~= nil and isParentInterfaceLoaded() then
        pcall(function()
            rootLayer:SetPos(state.settings.hudX or 32, state.settings.hudY or 120)
        end)
    end
end

function hud.SyncVisibility()
    if rootLayer == nil or not isParentInterfaceLoaded() then
        return
    end
    local shouldShow = (state.zone.inZone == true) or (state.settings.alwaysShowHud == true)
    pcall(function()
        rootLayer.hidden = not shouldShow
    end)
end

function hud.Refresh()
    if not isParentInterfaceLoaded() then
        return
    end
    local shouldShow = (state.zone.inZone == true) or (state.settings.alwaysShowHud == true)
    if not shouldShow then
        if rootLayer ~= nil then
            rootLayer.hidden = true
        end
        return
    end

    if rootLayer == nil and not buildUi() then
        return
    end

    rootLayer.hidden = false

    local skill = state.activeSkill or "agility"
    if not state.zone.inZone and state.settings.alwaysShowHud then
        pillText.content = "PREVIEW"
        pillText.colour = constants.ToVector4(constants.HUD_COLOURS.textAmber)
    elseif skill == "agility" then
        pillText.content = "AGILITY"
        pillText.colour = constants.ToVector4(constants.HUD_COLOURS.textCyan)
    elseif skill == "divination" then
        pillText.content = "DIVINATION"
        pillText.colour = constants.ToVector4(constants.HUD_COLOURS.textCyan)
    elseif skill == "mining" then
        pillText.content = "MINING"
        pillText.colour = constants.ToVector4(constants.HUD_COLOURS.textAmber)
    else
        pillText.content = "THRONE"
        pillText.colour = constants.ToVector4(constants.HUD_COLOURS.textMuted)
    end

    local statusMsg, statusColour = computeStatusLine(skill)
    primaryText.content = statusMsg
    primaryText.colour = constants.ToVector4(statusColour)
    if statusAccent ~= nil then
        statusAccent.colour = constants.ToVector4(statusColour)
    end

    local metrics = state.GetMetrics(skill)
    secondaryText.content = computeSecondaryLine(skill, metrics)

    local showCap = (skill == "agility" or skill == "divination")
    capGroup.hidden = not showCap
    if showCap then
        local pct = (metrics.progressRatio or 0) * 100
        capNumbersText.content = string.format(
            "%s / %s XP",
            formatNumber(metrics.accruedXp),
            formatNumber(constants.XP_CAP)
        )
        local barColour = metrics.capReached and constants.HUD_COLOURS.progressCap or constants.HUD_COLOURS.progressFill
        if capPctText ~= nil then
            capPctText.content = string.format("%.1f%%", pct)
            capPctText.colour = constants.ToVector4(barColour)
        end
        local fillW = math.floor(CONTENT_WIDTH * (metrics.progressRatio or 0))
        if fillW <= 0 then
            capBarFill.hidden = true
        else
            capBarFill.hidden = false
            capBarFill:SetSize(fillW, 9)
        end
        capBarFill.colour = constants.ToVector4(barColour)
        capEtaText.content = formatEta(metrics.etaSeconds)
    end

    local showLetters = state.settings.showLettersTracker == true
    lettersGroup.hidden = not showLetters

    local totalHeight = showCap and HEIGHT_WITH_CAP_COLLAPSED or HEIGHT_MINING_COLLAPSED
    if showLetters then
        local lettersY = showCap and 130 or 82
        lettersGroup:SetPos(PAD_X, lettersY)

        local doneCount = 0
        for i, entry in ipairs(state.letters) do
            if entry.handedIn then
                doneCount = doneCount + 1
            end
            local btn = letterButtons[i]
            if btn ~= nil then
                btn.hidden = state.lettersCollapsed == true
                if entry.handedIn then
                    btn.label = entry.short .. " +"
                elseif entry.obtained then
                    btn.label = entry.short .. " *"
                else
                    btn.label = entry.short
                end
            end
        end
        lettersHeaderText.content = string.format("MQC Sentient Letters (%d/4)", doneCount)
        lettersCollapseBtn.label = state.lettersCollapsed and "Show" or "Hide"

        if state.lettersCollapsed then
            totalHeight = showCap and HEIGHT_WITH_CAP_COLLAPSED or HEIGHT_MINING_COLLAPSED
        else
            totalHeight = showCap and HEIGHT_WITH_CAP_AND_LETTERS or HEIGHT_MINING_WITH_LETTERS
        end
    else
        totalHeight = showCap and 130 or 82
    end

    rootLayer:SetSize(PANEL_WIDTH, totalHeight)
    bgRect:SetSize(PANEL_WIDTH, totalHeight)
    borderRect:SetSize(PANEL_WIDTH, totalHeight)
end

function hud.Init()
    hud.Destroy()
    hud.Refresh()

    local events = {
        "ZONE_ENTERED",
        "ZONE_EXITED",
        "SUBAREA_CHANGED",
        "STATE_UPDATED",
        "SETTINGS_CHANGED",
        "LETTERS_CHANGED",
        "SESSION_RESET",
    }
    for _, evName in ipairs(events) do
        local token = state.Subscribe(evName, function()
            hud.Refresh()
        end)
        if token ~= nil then
            listenerTokens[#listenerTokens + 1] = { event = evName, token = token }
        end
    end

    local posToken = state.Subscribe("HUD_POSITION_CHANGED", function()
        hud.SyncPosition()
        hud.Refresh()
    end)
    if posToken ~= nil then
        listenerTokens[#listenerTokens + 1] = { event = "HUD_POSITION_CHANGED", token = posToken }
    end
end

function hud.Destroy()
    for _, sub in ipairs(listenerTokens) do
        state.Unsubscribe(sub.event, sub.token)
    end
    listenerTokens = {}

    if rootLayer ~= nil and isParentInterfaceLoaded() then
        pcall(function()
            rootLayer:Destroy()
        end)
    end

    rootLayer = nil
    bgRect = nil
    borderRect = nil
    headerRect = nil
    headerDivider = nil
    titleText = nil
    pillRect = nil
    pillBorder = nil
    pillText = nil
    statusAccent = nil
    primaryText = nil
    secondaryText = nil
    capGroup = nil
    capBarTrack = nil
    capBarBorder = nil
    capBarFill = nil
    capNumbersText = nil
    capPctText = nil
    capEtaText = nil
    lettersGroup = nil
    lettersDivider = nil
    lettersHeaderText = nil
    lettersCollapseBtn = nil
    letterButtons = {}
end

return hud
