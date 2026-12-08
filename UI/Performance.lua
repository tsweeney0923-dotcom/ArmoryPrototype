-- Extracted from original working source.
local addonName, ns = ...

-- ============================================================================
-- 7B. PERFORMANCE & RESOURCE MONITOR (/armoryperf)
-- ============================================================================

ns.perfPanel = nil
-- ============================================================
-- AUTO GARBAGE COLLECTION SETTINGS
-- Disabled by default to avoid unnecessary performance pauses.
-- ============================================================

local AUTO_GC_THRESHOLD_KB = 1024
local AUTO_GC_INTERVAL = 60

local lastAutoGC = 0
local lastAutoGCText = 'Never'

local function AutoGCEnabled()
    ArmoryPrototypeDB = ArmoryPrototypeDB or {}
    ArmoryPrototypeDB.settings = ArmoryPrototypeDB.settings or {}

    return ArmoryPrototypeDB.settings.autoGCEnabled == true
end

local function CheckAutoGC(memKB)

    -- Only collect when the user enables Auto GC.
    if not AutoGCEnabled() then return end

    -- Avoid forcing garbage collection during combat.
    if InCombatLockdown() then return end

    -- Only collect when addon memory exceeds the threshold.
    if memKB < AUTO_GC_THRESHOLD_KB then return end

    -- Prevent collections from running too frequently.
    local now = GetTime()

    if lastAutoGC > 0
        and (now - lastAutoGC) < AUTO_GC_INTERVAL then
        return
    end

    -- Run garbage collection.
    collectgarbage('collect')

    lastAutoGC = now
    lastAutoGCText = date('%H:%M:%S')

end
function ns.BuildPerfMonitor()
  ns.perfPanel = CreateFrame('Frame', 'ArmoryPrototypePerfWindow', UIParent)
  table.insert(UISpecialFrames, 'ArmoryPrototypePerfWindow')
  -- Extra space for automatic garbage collection controls.
ns.perfPanel:SetSize(290, 220)
  ns.perfPanel:SetPoint('TOPRIGHT', UIParent, 'TOPRIGHT', -40, -240)
  ns.perfPanel:SetFrameStrata('DIALOG')
  ns.perfPanel:SetClampedToScreen(true)
  ns.perfPanel:SetMovable(true)
  ns.perfPanel:EnableMouse(true)
  ns.perfPanel:RegisterForDrag('LeftButton')
  ns.perfPanel:SetScript('OnDragStart', ns.perfPanel.StartMoving)
  ns.perfPanel:SetScript('OnDragStop', ns.perfPanel.StopMovingOrSizing)
  ns.Backdrop(ns.perfPanel)
  ns.perfPanel:Hide()

  local title = ns.Text(ns.perfPanel, 15, {.94, .78, .47})
  title:SetPoint('TOPLEFT', 14, -12)
  title:SetText('ADDON RESOURCE MONITOR')

  local close = ns.Button(ns.perfPanel, 'X', 24, 22)
  close:SetPoint('TOPRIGHT', -8, -8)
  close:SetScript('OnClick', function() ns.perfPanel:Hide() end)

  local body = ns.Text(ns.perfPanel, 11)
  body:SetPoint('TOPLEFT', 14, -42)
  body:SetWidth(262)
  body:SetJustifyH('LEFT')

  local cpuBtn = ns.Button(ns.perfPanel, 'Toggle CPU Profiling', 150, 24)
  cpuBtn:SetPoint('BOTTOMLEFT', 14, 12)
  cpuBtn:SetScript('OnClick', function()
    local enabled = GetCVarBool('scriptProfile')
    SetCVar('scriptProfile', enabled and '0' or '1')
    ReloadUI()
  end)

  local gcBtn = ns.Button(ns.perfPanel, 'Run GC', 95, 24)
  gcBtn:SetPoint('BOTTOMRIGHT', -14, 12)
  gcBtn:SetScript('OnClick', function()
    collectgarbage('collect')
  end)

  -- ============================================================
-- AUTO GC TOGGLE
-- Saves the preference using existing addon SavedVariables.
-- ============================================================

local autoGCBtn = ns.Button(
    ns.perfPanel,
    'Auto GC: OFF',
    125,
    24
)

autoGCBtn:SetPoint(
    'BOTTOMLEFT',
    ns.perfPanel,
    'BOTTOMLEFT',
    14,
    43
)

autoGCBtn:SetScript('OnClick', function()

    local enabled = not AutoGCEnabled()

    ArmoryPrototypeDB.settings.autoGCEnabled = enabled

    autoGCBtn:SetText(
        enabled and 'Auto GC: ON' or 'Auto GC: OFF'
    )

end)
    -- Initialize the button from the saved Auto GC preference.
-- Ensures the correct state appears immediately when opened.
autoGCBtn:SetText(
    AutoGCEnabled() and 'Auto GC: ON' or 'Auto GC: OFF'
)


  -- Refresh stats once every 1.0 second while the window is open
  local elapsedTotal = 0
  ns.perfPanel:SetScript('OnUpdate', function(_, elapsed)
    elapsedTotal = elapsedTotal + elapsed
    if elapsedTotal < 1.0 then return end
    elapsedTotal = 0

    UpdateAddOnMemoryUsage()
    local memKB = GetAddOnMemoryUsage(addonName) or 0
      -- ============================================================
-- AUTOMATIC GARBAGE COLLECTION
-- Evaluated once per monitor refresh, not every game frame.
-- ============================================================

CheckAutoGC(memKB)

autoGCBtn:SetText(
    AutoGCEnabled() and 'Auto GC: ON' or 'Auto GC: OFF'
)
    local memText = memKB >= 1024
      and ('%.2f MB'):format(memKB / 1024)
      or ('%.1f KB'):format(memKB)

    local cpuEnabled = GetCVarBool('scriptProfile')
    local cpuText = '|cff888888Disabled (click Toggle below)|r'
    if cpuEnabled then
      UpdateAddOnCPUUsage()
      local cpuMs = GetAddOnCPUUsage(addonName) or 0
      cpuText = ('|cff1eff00%.2f ms total|r'):format(cpuMs)
    end

      local fps = GetFramerate() or 0
    body:SetText(
      ('Addon:   |cffffd100%s|r\n' ..
       'Memory:  |cff66ccff%s|r\n' ..
       'CPU:     %s\n' ..
       'Refresh: |cff1eff00%.3f ms|r (%.0f us)  [Max: %.3f]\n' ..
       'Runs:    %d   |   Client: %.0f FPS'):format(
         addonName,
         memText,
         cpuText,
         ns.lastRefreshMs,
         ns.lastRefreshMs * 1000,
         ns.maxRefreshMs,
         ns.refreshCount,
         fps
       )
    )

    cpuBtn:SetText(cpuEnabled and 'Disable CPU (Reload)' or 'Enable CPU (Reload)')
  end)
end
