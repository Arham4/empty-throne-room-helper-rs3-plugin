-- src/settings.lua
-- Populates the native Plugin Hub Settings panel via Event.SettingsLayerReady
-- and binds controls directly to typed PersistentDB storage and reactive state.

local constants = require("src/constants")
local state = require("src/state")
local storage = require("src/storage")

local settings = {}

local HOOK_REF = "etr_settings_layer_ready"
local isSubscribed = false
local settingsRoot = nil
local manualStatusText = nil
local permStatusText = nil

local function getFont()
    if id and id.Font and id.Font.MUSEO_SANS_15PT_REGULAR then
        return id.Font.MUSEO_SANS_15PT_REGULAR
    end
    if config and config.Font and config.Font.MUSEO_SANS_15PT_REGULAR then
        return config.Font.MUSEO_SANS_15PT_REGULAR
    end
    return nil
end

local function applyFont(comp)
    local f = getFont()
    if f ~= nil and comp ~= nil then
        pcall(function()
            comp.font = f
        end)
    end
end

local function styleId(name)
    if id and id.StyleSheet then
        return id.StyleSheet[name]
    end
    return nil
end

local function hasPermission(permEnum)
    if Plugin == nil or Plugin.HasPermission == nil or permEnum == nil then
        return false
    end
    local ok, granted = pcall(function()
        return Plugin.HasPermission(permEnum)
    end)
    return ok and granted == true
end

local function formatNum(n)
    local s = tostring(math.floor((tonumber(n) or 0) + 0.5))
    while true do
        local nextStr, k = string.gsub(s, "^(-?%d+)(%d%d%d)", "%1,%2")
        s = nextStr
        if k == 0 then
            break
        end
    end
    return s
end

local function updateStatusTexts()
    if manualStatusText ~= nil then
        manualStatusText.content = string.format(
            "Accrued -> Agi: %s / 800k  |  Div: %s / 800k",
            formatNum(state.agility.accruedXp),
            formatNum(state.divination.accruedXp)
        )
    end
    if permStatusText ~= nil then
        local chatOk = hasPermission(PluginPermissions and PluginPermissions.chatAccess)
        local trackOk = hasPermission(PluginPermissions and PluginPermissions.trackingAccess)
        local calStatus = constants.ZONE_BOUNDS.verified and "Verified" or "Phase 0 Uncalibrated"
        permStatusText.content = string.format(
            "chatAccess: %s  |  trackingAccess: %s  |  Bounds: %s",
            chatOk and "Granted" or "Declined",
            trackOk and "Granted" or "Declined",
            calStatus
        )
    end
end

local function addLabel(parent, x, y, w, h, text, rgba)
    local lbl = ui.Text.new(parent)
    lbl:SetPos(x, y)
    lbl:SetSize(w, h)
    lbl.content = text
    lbl.colour = constants.ToVector4(rgba or constants.HUD_COLOURS.textPrimary)
    applyFont(lbl)
    return lbl
end

local function addCheck(parent, x, y, w, h, label, settingKey)
    local chk = ui.Check.new(parent)
    chk:SetPos(x, y)
    chk:SetSize(w, h)
    local s = styleId("CHECKBOX_DEFAULT")
    if s ~= nil then
        chk.stylesheetID = s
    end
    if ui.CheckAlignMode and ui.CheckAlignMode.INLINE then
        chk.alignment = ui.CheckAlignMode.INLINE
    end
    chk.label = label
    chk.value = state.settings[settingKey] == true

    if ui.Hook and ui.Hook.ONBUTTONPRESSED then
        chk:Subscribe(ui.Hook.ONBUTTONPRESSED, "etr_set_" .. settingKey, function(comp, ticked)
            local newVal
            if ticked ~= nil then
                newVal = (ticked == true or ticked == 1)
            else
                newVal = (comp.value == true or comp.value == 1)
            end
            storage.SaveSetting(settingKey, newVal)
            state.Emit("SETTINGS_CHANGED", { key = settingKey, value = newVal })
            state.Emit("STATE_UPDATED", { reason = "settings" })
        end)
    end
    return chk
end

local function addSlider(parent, x, y, w, titlePrefix, unitSuffix, minV, maxV, settingKey)
    local curVal = math.floor(tonumber(state.settings[settingKey]) or minV)
    local lbl = addLabel(parent, x, y, w, 16, string.format("%s: %d%s", titlePrefix, curVal, unitSuffix))

    if ui.Slider and ui.Slider.new then
        local okSlider, slider = pcall(function()
            return ui.Slider.new(parent)
        end)
        if okSlider and slider ~= nil then
            pcall(function()
                slider:SetPos(x, y + 18)
                slider:SetSize(w, 24)
                local s = styleId("SLIDER_DEFAULT")
                if s ~= nil then
                    slider.stylesheetID = s
                end
                if slider.Setup then
                    slider:Setup(minV, maxV, curVal, 1, 1)
                end
                if ui.Hook and ui.Hook.ONSELECTIONCHANGED then
                    slider:Subscribe(ui.Hook.ONSELECTIONCHANGED, "etr_sld_" .. settingKey, function(comp, val)
                        local num = math.floor(constants.Clamp(tonumber(val) or tonumber(comp.value) or curVal, minV, maxV))
                        lbl.content = string.format("%s: %d%s", titlePrefix, num, unitSuffix)
                        storage.SaveSetting(settingKey, num)
                        state.Emit("SETTINGS_CHANGED", { key = settingKey, value = num })
                    end)
                end
            end)
            return slider, lbl
        end
    end

    local function applyStep(delta)
        local cur = math.floor(tonumber(state.settings[settingKey]) or curVal)
        local nextVal = math.floor(constants.Clamp(cur + delta, minV, maxV))
        lbl.content = string.format("%s: %d%s", titlePrefix, nextVal, unitSuffix)
        storage.SaveSetting(settingKey, nextVal)
        state.Emit("SETTINGS_CHANGED", { key = settingKey, value = nextVal })
    end

    local step = (maxV - minV >= 50) and 5 or 1
    addButton(parent, x, y + 18, 44, 22, "-" .. tostring(step), "etr_step_dec_" .. settingKey, function()
        applyStep(-step)
    end)
    addButton(parent, x + 50, y + 18, 44, 22, "+" .. tostring(step), "etr_step_inc_" .. settingKey, function()
        applyStep(step)
    end)
    return nil, lbl
end

local function addButton(parent, x, y, w, h, label, hookName, onClick)
    local btn = ui.Button.new(parent)
    btn:SetPos(x, y)
    btn:SetSize(w, h)
    local s = styleId("BUTTON_DEFAULT")
    if s ~= nil then
        btn.stylesheetID = s
    end
    btn.label = label
    if ui.Hook and ui.Hook.ONBUTTONPRESSED then
        btn:Subscribe(ui.Hook.ONBUTTONPRESSED, hookName, function()
            onClick()
        end)
    end
    return btn
end

function settings.Build(event)
    local parent = event and (event.component or event.layer) or event
    if parent == nil or ui == nil or ui.Layer == nil then
        return
    end

    if settingsRoot ~= nil then
        pcall(function()
            settingsRoot:Destroy()
        end)
        settingsRoot = nil
    end

    settingsRoot = ui.Layer.new(parent)
    settingsRoot:SetPos(0, 0)
    settingsRoot:SetSize(560, 410)

    -- Left Column: Modules, Overlays, and HUD Options
    local lx = 10
    local lw = 256
    addLabel(settingsRoot, lx, 6, lw, 18, "Modules & Overlays", constants.HUD_COLOURS.textCyan)

    local leftChecks = {
        { label = "Enable Agility module", key = "enableAgility" },
        { label = "Enable Divination module", key = "enableDivination" },
        { label = "Enable Mining (Dark Animica)", key = "enableMining" },
        { label = "Show 3D World Overlays", key = "showWorldOverlays" },
        { label = "Overlays Always On Top", key = "overlaysAlwaysOnTop" },
        { label = "Show Sentient Letters tracker", key = "showLettersTracker" },
        { label = "Always Show HUD (reposition)", key = "alwaysShowHud" },
    }
    for idx, item in ipairs(leftChecks) do
        addCheck(settingsRoot, lx, 28 + (idx - 1) * 30, lw, 26, item.label, item.key)
    end

    -- Left Column Bottom: Action Buttons
    addButton(settingsRoot, lx, 250, 124, 28, "Reset Session XP/hr", "etr_btn_reset_session", function()
        state.ResetSession(state.nowSeconds)
        updateStatusTexts()
    end)

    addButton(settingsRoot, lx + 132, 250, 124, 28, "Reset HUD Position", "etr_btn_reset_hud", function()
        storage.SaveSetting("hudX", constants.DEFAULT_SETTINGS.hudX)
        storage.SaveSetting("hudY", constants.DEFAULT_SETTINGS.hudY)
        state.Emit("HUD_POSITION_CHANGED", {
            x = constants.DEFAULT_SETTINGS.hudX,
            y = constants.DEFAULT_SETTINGS.hudY,
        })
    end)

    -- Right Column: Audio Alerts, Sliders, and Manual XP Cap Offset
    local rx = 284
    local rw = 264
    addLabel(settingsRoot, rx, 6, rw, 18, "Alerts & Timing", constants.HUD_COLOURS.textCyan)

    local rightChecks = {
        { label = "Enable Sound Alerts", key = "enableSoundAlerts" },
        { label = "Alert on Empowered Switch", key = "alertOnEmpoweredSwitch" },
        { label = "Alert on Wrong Bike / Node", key = "alertOnWrongNode" },
        { label = "Alert on Idle", key = "alertOnIdle" },
    }
    for idx, item in ipairs(rightChecks) do
        addCheck(settingsRoot, rx, 28 + (idx - 1) * 28, rw, 24, item.label, item.key)
    end

    addSlider(settingsRoot, rx, 146, rw, "Alert Volume", "%", 0, 100, "alertVolume")
    addSlider(settingsRoot, rx, 192, rw, "Idle Threshold", "s", 4, 20, "idleThresholdSeconds")
    addSlider(settingsRoot, rx, 238, rw, "Alert Cooldown", "s", 1, 15, "alertCooldownSeconds")

    -- Manual XP Cap Offset (fallback when cap VarPlayer is unavailable)
    addLabel(settingsRoot, rx, 290, rw, 16, "Manual 800k Cap Baseline XP", constants.HUD_COLOURS.textCyan)
    local offsetInput = nil
    if ui.InputField and ui.InputField.new then
        local okIn, fld = pcall(function()
            return ui.InputField.new(settingsRoot)
        end)
        if okIn and fld ~= nil then
            offsetInput = fld
            pcall(function()
                offsetInput:SetPos(rx, 310)
                offsetInput:SetSize(130, 26)
                local inStyle = styleId("INPUT_DEFAULT")
                if inStyle ~= nil then
                    offsetInput.stylesheetID = inStyle
                end
                if offsetInput.Setup and ui.TextContentVisibilityMode and ui.InputFieldFilterMode then
                    offsetInput:Setup(
                        ui.TextContentVisibilityMode.VISIBLE,
                        ui.InputFieldFilterMode.NUMERIC or ui.InputFieldFilterMode.NUMBERS or ui.InputFieldFilterMode.NONE,
                        7
                    )
                end
                offsetInput.emptyText = "0 - 800000"
                offsetInput.content = tostring(math.floor(state.agility.accruedXp or 0))
            end)
        end
    end

    local function applyOffsetFor(skillKey)
        if offsetInput == nil then
            return
        end
        local parsed = tonumber(offsetInput.content)
        if parsed ~= nil then
            state.SetBaselineXp(skillKey, parsed)
            storage.SaveProgress()
            updateStatusTexts()
        end
    end

    addButton(settingsRoot, rx + 136, 310, 62, 26, "Set Agi", "etr_btn_set_agi_cap", function()
        applyOffsetFor("agility")
    end)
    addButton(settingsRoot, rx + 202, 310, 62, 26, "Set Div", "etr_btn_set_div_cap", function()
        applyOffsetFor("divination")
    end)

    -- Footer Status Readouts
    manualStatusText = addLabel(settingsRoot, lx, 348, 538, 18, "", constants.HUD_COLOURS.textMuted)
    permStatusText = addLabel(settingsRoot, lx, 372, 538, 22, "", constants.HUD_COLOURS.textMuted)
    updateStatusTexts()
end

function settings.Init()
    settings.Destroy()
    if Event and Event.SettingsLayerReady and Event.SettingsLayerReady.Subscribe then
        Event.SettingsLayerReady.Subscribe(HOOK_REF, function(ev)
            settings.Build(ev)
        end)
        isSubscribed = true
    end
end

function settings.Destroy()
    if isSubscribed and Event and Event.SettingsLayerReady and Event.SettingsLayerReady.Unsubscribe then
        pcall(function()
            Event.SettingsLayerReady.Unsubscribe(HOOK_REF)
        end)
    end
    isSubscribed = false
    if settingsRoot ~= nil then
        pcall(function()
            settingsRoot:Destroy()
        end)
    end
    settingsRoot = nil
    manualStatusText = nil
    permStatusText = nil
end

return settings
