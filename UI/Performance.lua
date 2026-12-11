-- Extracted from original working source.
local addonName, ns = ...

-- Module Manager lifecycle gate. Individual diagnostic preferences remain saved.
local function DeveloperToolsEnabled()
  return not ns.ModuleManager or ns.ModuleManager:IsEnabled('DeveloperTools')
end



-- ============================================================================
-- 7B. PERFORMANCE & RESOURCE MONITOR (/armoryperf)
-- ============================================================================

ns.perfPanel = nil

local AUTO_GC_THRESHOLD_KB = 1024
local AUTO_GC_INTERVAL = 60

local lastAutoGC = 0
local lastAutoGCText = 'Never'
local autoGCStatus = 'Idle'

local function AutoGCEnabled()
  if not DeveloperToolsEnabled() then return false end
  ArmoryPrototypeDB = ArmoryPrototypeDB or {}
  ArmoryPrototypeDB.settings = ArmoryPrototypeDB.settings or {}
  return ArmoryPrototypeDB.settings.autoGCEnabled == true
end

local function CheckAutoGC(memKB)
  if not AutoGCEnabled() then
    autoGCStatus = 'Off'
    return
  end

  if InCombatLockdown() then
    if memKB >= AUTO_GC_THRESHOLD_KB then
      autoGCStatus = '|cffffaa00Skipped (In Combat)|r'
    end
    return
  end

  if memKB < AUTO_GC_THRESHOLD_KB then
    autoGCStatus = 'Armed (< 1 MB) | Last: ' .. lastAutoGCText
    return
  end

  local now = GetTime()
  if lastAutoGC > 0 and (now - lastAutoGC) < AUTO_GC_INTERVAL then
    local rem = math.ceil(AUTO_GC_INTERVAL - (now - lastAutoGC))
    autoGCStatus = ('Cooldown (%ds) | Last: %s'):format(rem, lastAutoGCText)
    return
  end

  collectgarbage('collect')
  lastAutoGC = now
  lastAutoGCText = date('%H:%M:%S')
  autoGCStatus = '|cff1eff00Collected at ' .. lastAutoGCText .. '|r'
end

function ns.BuildPerfMonitor()
  -- Build is retained for compatibility with existing callers; visibility is gated.

  if ns.perfPanel then return ns.perfPanel end
  ns.perfPanel = CreateFrame('Frame', 'ArmoryPrototypePerfWindow', UIParent)
  ns.perfPanel:HookScript('OnShow', function(self)
    if not DeveloperToolsEnabled() then self:Hide() end
  end)
  -- Register only this addon-owned window for live global/module scaling.
  if ns.ScaleManager then
    ns.ScaleManager:RegisterFrame('DeveloperTools', ns.perfPanel)
  end
  table.insert(UISpecialFrames, 'ArmoryPrototypePerfWindow')
  ns.perfPanel:SetSize(315, 235)
  ns.perfPanel:SetClampedToScreen(true)
  ns.perfPanel:SetMovable(true)
  ns.perfPanel:EnableMouse(true)
  ns.perfPanel:RegisterForDrag('LeftButton')

  if ArmoryPrototypeDB and ArmoryPrototypeDB.perfWindowPos then
    local p, rp, x, y = unpack(ArmoryPrototypeDB.perfWindowPos)
    ns.perfPanel:SetPoint(p, UIParent, rp, x, y)
  else
    ns.perfPanel:SetPoint('TOPRIGHT', UIParent, 'TOPRIGHT', -40, -240)
  end
    if ns.LayoutManager then ns.LayoutManager:Register('ResourceMonitor',ns.perfPanel) end
  ns.perfPanel:SetUserPlaced(false)

  ns.perfPanel:SetScript('OnDragStart', ns.perfPanel.StartMoving)
  ns.perfPanel:SetScript('OnDragStop', function(self)
    self:StopMovingOrSizing()
    local p, _, rp, x, y = self:GetPoint()
    ArmoryPrototypeDB = ArmoryPrototypeDB or {}
    ArmoryPrototypeDB.perfWindowPos = { p, rp, x, y }
  end)

  ns.EnableWindowFocus(ns.perfPanel)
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
  body:SetWidth(287)
  body:SetJustifyH('LEFT')

  local cpuBtn = ns.Button(ns.perfPanel, 'Toggle CPU Profiling', 165, 24)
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
    lastAutoGCText = date('%H:%M:%S') .. ' (Manual)'
  end)

  local autoGCBtn = ns.Button(ns.perfPanel, 'Auto GC: OFF', 125, 24)
  autoGCBtn:SetPoint('BOTTOMLEFT', ns.perfPanel, 'BOTTOMLEFT', 14, 43)
  autoGCBtn:SetScript('OnClick', function()
    local enabled = not AutoGCEnabled()
    ArmoryPrototypeDB.settings.autoGCEnabled = enabled
    autoGCBtn:SetText(enabled and 'Auto GC: ON' or 'Auto GC: OFF')
  end)
  autoGCBtn:SetText(AutoGCEnabled() and 'Auto GC: ON' or 'Auto GC: OFF')

  local elapsedTotal = 0
  ns.perfPanel:SetScript('OnUpdate', function(_, elapsed)
    if not DeveloperToolsEnabled() then return end
    elapsedTotal = elapsedTotal + elapsed
    if elapsedTotal < 1.0 then return end
    elapsedTotal = 0

    UpdateAddOnMemoryUsage()
    local memKB = GetAddOnMemoryUsage(addonName) or 0
    CheckAutoGC(memKB)

    autoGCBtn:SetText(AutoGCEnabled() and 'Auto GC: ON' or 'Auto GC: OFF')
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
       'Runs:    %d   |   Client: %.0f FPS\n' ..
       'Auto GC: %s'):format(
         addonName,
         memText,
         cpuText,
         ns.lastRefreshMs,
         ns.lastRefreshMs * 1000,
         ns.maxRefreshMs,
         ns.refreshCount,
         fps,
         autoGCStatus
       )
    )

    cpuBtn:SetText(cpuEnabled and 'Disable CPU (Reload)' or 'Enable CPU (Reload)')
  end)
end
