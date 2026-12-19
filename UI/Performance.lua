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

local function measurement(value)
  if type(issecretvalue) == 'function' and issecretvalue(value) then return nil end
  if type(value) == 'number' and value == value and value >= 0 and value < math.huge then
    return value
  end
end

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
  ns.perfPanel:SetSize(480, 320)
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
  local widgets = ns.SettingsControls.CreateFactory(ns.perfPanel)
  local tokens = ns.SettingsControls.ThemeTokens()
  local background = ns.perfPanel:CreateTexture(nil, 'BACKGROUND')
  background:SetAllPoints()
  background._themeRole = 'background'
  ns.ThemeSurfaces[background] = true
  ns.SettingsControls.SetColor(background, tokens.background)
  ns.ApplyBorder(ns.perfPanel, unpack(tokens.windowBorder))
  ns.ThemeBorders[ns.perfPanel] = {role='windowBorder', alpha=tokens.windowBorder[4]}
  ns.perfPanel:Hide()

  local title = ns.SettingsControls.Label(ns.perfPanel, 'ADDON RESOURCE MONITOR', 15)
  title:SetPoint('TOPLEFT', 14, -12)
  title:SetText('ADDON RESOURCE MONITOR')

  local close = ns.SettingsControls.CreateAction(ns.perfPanel, 'X', 24, 22, false)
  close:SetPoint('TOPRIGHT', -8, -8)
  close:SetScript('OnClick', function() ns.perfPanel:Hide() end)

  local scroll = CreateFrame('ScrollFrame', nil, ns.perfPanel, 'UIPanelScrollFrameTemplate')
  scroll:SetPoint('TOPLEFT', 14, -42)
  scroll:SetPoint('BOTTOMRIGHT', -18, 87)
  scroll:EnableMouseWheel(true)
  local content = CreateFrame('Frame', nil, scroll)
  content:SetSize(440, 160)
  scroll:SetScrollChild(content)
  local body = ns.SettingsControls.Label(content, '', 11)
  body:SetPoint('TOPLEFT', 0, 0)
  body:SetJustifyH('LEFT')

  local cpuBtn = ns.SettingsControls.CreateAction(ns.perfPanel, 'Toggle CPU Profiling', 220, 24, false)
  cpuBtn:SetPoint('BOTTOMLEFT', 14, 12)
  cpuBtn:SetScript('OnClick', function()
    local enabled = GetCVarBool('scriptProfile')
    SetCVar('scriptProfile', enabled and '0' or '1')
    ReloadUI()
  end)

  local gcBtn = ns.SettingsControls.CreateAction(ns.perfPanel, 'Run GC', 95, 24, false)
  gcBtn:SetPoint('BOTTOMRIGHT', -14, 12)
  gcBtn:SetScript('OnClick', function()
    collectgarbage('collect')
    lastAutoGCText = date('%H:%M:%S') .. ' (Manual)'
  end)

  local autoGCBtn
  autoGCBtn = widgets.CreateToggle('Auto GC', AutoGCEnabled(), 14, 0, 230, function()
    local enabled = not AutoGCEnabled()
    ArmoryPrototypeDB.settings.autoGCEnabled = enabled
    autoGCBtn:SetSelected(enabled)
  end)
  local function layout()
    local width = ns.perfPanel:GetWidth()
    local stacked = width < 365
    gcBtn:ClearAllPoints()
    gcBtn:SetPoint('BOTTOMRIGHT', -14, stacked and 44 or 12)
    autoGCBtn:ClearAllPoints()
    autoGCBtn:SetPoint('BOTTOMLEFT', 14, stacked and 78 or 43)
    autoGCBtn:SetWidth(math.min(230, width - 28))
    title:SetWidth(width - 54)
    ns.PanelTemplate:LayoutScrollArea(scroll, content, stacked and 120 or 87, 18, 38,
      function(available)
        content:SetWidth(available)
        body:SetWidth(available)
        return math.max(14, body:GetStringHeight() + 8)
      end)
  end
  scroll:SetScript('OnMouseWheel', function(self, delta)
    local maximum = math.max(0, content:GetHeight() - self:GetHeight())
    self:SetVerticalScroll(math.max(0, math.min(maximum, self:GetVerticalScroll() - delta * 30)))
  end)
  local function fit()
    local scale = ns.perfPanel:GetScale()
    ns.perfPanel:SetSize(math.min(480, UIParent:GetWidth() / scale - 16),
      math.min(320, UIParent:GetHeight() / scale - 16))
    layout()
  end
  ns.perfPanel:RegisterEvent('DISPLAY_SIZE_CHANGED')
  ns.perfPanel:RegisterEvent('UI_SCALE_CHANGED')
  ns.perfPanel:SetScript('OnEvent', fit)
  ns.perfPanel:HookScript('OnShow', function()
    ns.SettingsControls.RefreshControl(autoGCBtn, AutoGCEnabled())
    fit()
  end)
  hooksecurefunc(ns.perfPanel, 'SetScale', fit)
  ns.perfPanel.autoGCToggle, ns.perfPanel.cpuButton, ns.perfPanel.gcButton = autoGCBtn, cpuBtn, gcBtn
  ns.perfPanel.resourceText = body
  fit()

  local elapsedTotal = 0
  ns.perfPanel:SetScript('OnUpdate', function(_, elapsed)
    if not DeveloperToolsEnabled() then return end
    elapsedTotal = elapsedTotal + elapsed
    if elapsedTotal < 1.0 then return end
    elapsedTotal = 0

    local memKB
    if type(UpdateAddOnMemoryUsage) == 'function' and type(GetAddOnMemoryUsage) == 'function' then
      UpdateAddOnMemoryUsage()
      memKB = measurement(GetAddOnMemoryUsage(addonName))
    end
    if memKB then
      CheckAutoGC(memKB)
    else
      autoGCStatus = AutoGCEnabled() and 'Unavailable (memory N/A)' or 'Off'
    end

    autoGCBtn:SetSelected(AutoGCEnabled())
    local memText = 'N/A'
    if memKB then
      memText = memKB >= 1024 and ('%.2f MB'):format(memKB / 1024) or ('%.1f KB'):format(memKB)
    end

    local cpuEnabled = GetCVarBool('scriptProfile')
    local cpuText = '|cff888888Disabled (enable below; reload required)|r'
    if cpuEnabled then
      local cpuMs
      if type(UpdateAddOnCPUUsage) == 'function' and type(GetAddOnCPUUsage) == 'function' then
        UpdateAddOnCPUUsage()
        cpuMs = measurement(GetAddOnCPUUsage(addonName))
      end
      cpuText = cpuMs and ('|cff1eff00%.2f ms total|r'):format(cpuMs) or 'N/A'
    end

    local fps = type(GetFramerate) == 'function' and measurement(GetFramerate()) or nil
    local refresh, maximum, count = measurement(ns.lastRefreshMs), measurement(ns.maxRefreshMs),
      measurement(ns.refreshCount)
    body:SetText(
      ('Addon:   |cffffd100%s|r\n' ..
       'Addon memory: |cff66ccff%s|r\n' ..
       'Cumulative CPU time: %s\n' ..
       'Refresh/update: %s  [Max: %s]\n' ..
       'Refresh sampling count: %s   |   Client: %s FPS\n' ..
       'Automatic GC / cooldown: %s'):format(
         addonName,
         memText,
         cpuText,
         refresh and ('|cff1eff00%.3f ms|r (%.0f us)'):format(refresh, refresh * 1000) or 'N/A',
         maximum and ('%.3f'):format(maximum) or 'N/A',
         count and count % 1 == 0 and tostring(count) or 'N/A',
         fps and ('%.0f'):format(fps) or 'N/A',
         autoGCStatus
       )
    )

    cpuBtn.label:SetText(cpuEnabled and 'Disable CPU (Reload)' or 'Enable CPU (Reload)')
    layout()
  end)
end
