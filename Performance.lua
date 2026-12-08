-- Extracted from original working source.
local addonName, ns = ...

-- ============================================================================
-- 7B. PERFORMANCE & RESOURCE MONITOR (/armoryperf)
-- ============================================================================

ns.perfPanel = nil
function ns.BuildPerfMonitor()
  ns.perfPanel = CreateFrame('Frame', 'ArmoryPrototypePerfWindow', UIParent)
  table.insert(UISpecialFrames, 'ArmoryPrototypePerfWindow')
  ns.perfPanel:SetSize(290, 175)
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

  -- Refresh stats once every 1.0 second while the window is open
  local elapsedTotal = 0
  ns.perfPanel:SetScript('OnUpdate', function(_, elapsed)
    elapsedTotal = elapsedTotal + elapsed
    if elapsedTotal < 1.0 then return end
    elapsedTotal = 0

    UpdateAddOnMemoryUsage()
    local memKB = GetAddOnMemoryUsage(addonName) or 0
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
