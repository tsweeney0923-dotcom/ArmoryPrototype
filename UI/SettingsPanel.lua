-- Modern Armory Settings Window
local addonName, ns = ...

local nav = {
  {'General',{'Window Behavior','Navigation','Scaling','Layout','Modules','Profiles'}},
  {'Appearance',{'Themes','Colors','Textures','Character Model'}},
  {'Character Sheet',{'Equipment','Statistics','Gear Audit'}},
  {'Minimap',{'General','Button Drawer'}},
  {'Action Bars',{'Bar 1','Bar 2','Bar 3','Bar 4','Bar 5','Bar 6','Bar 7','Bar 8','Stance Bar','Hotkeys'}},
  {'Cast Bars',{'Player','Target','Focus'}},
  {'Utility Bar',{'General','Categories','Layout','Buttons','Popups','Appearance','Entries'}},
  {'Unit Frames',{'Player Frame','Target Frame','Party Frames','Raid Frames'}},
  {'Enhanced QoL',{'General','Dungeon','Inventory','Layout','Mythic+'}},
  {'Bags',{'Inventory','Recent Items','Triage','Item Locations','Item Indicators','Character Bank','Warband Bank','Bank','Sorting','Categories'}},
  {'Quest Tracker',{'General','Objectives','Tracking'}},
  {'World Map',{'General','Map Pins'}},
  {'Tooltips',{'General','Appearance','Content'}},
  {'Whispers',{'General','History & Actions'}},
  {'Stat Priority',{'Recommended','Custom Priority'}},
  {'Gear Evaluation',{'Weight Profiles','Pawn Import','Comparisons'}},
  {'Developer Tools',{'Performance','Module Profiler','Bug Catcher','Debug Log','Garbage Collection'}},
}

local Controls = ns.SettingsControls
local ThemeTokens, SetColor = Controls.ThemeTokens, Controls.SetColor
local Label, StyledButton = Controls.Label, Controls.CreateAction

local function Block(parent, x, y, w, h, r, g, b, a, themeRole)
  local t = parent:CreateTexture(nil, 'BACKGROUND')
  t:SetPoint('TOPLEFT', x, y)
  t:SetSize(w, h)
  t._themeBaseColor = {r or 0.10, g or 0.11, b or 0.13, a or 0.96}
  t._themeRole = themeRole
  SetColor(t, (themeRole and ThemeTokens()[themeRole]) or t._themeBaseColor)
  if themeRole then ns.ThemeSurfaces[t] = true end
  return t
end

local function CreateCard(parent, x, y, w, h, bgR, bgG, bgB)
  local card = CreateFrame('Frame', nil, parent)
  card:SetPoint('TOPLEFT', x, y)
  card:SetSize(w, h)
  card.bg = card:CreateTexture(nil, 'BACKGROUND')
  card.bg:SetAllPoints()
  card.bg._themeBaseColor = {bgR or 0.085, bgG or 0.095, bgB or 0.11, 0.94}
  card.bg._themeRole = 'card'
  local tokens = ThemeTokens()
  SetColor(card.bg, tokens.id == 'modernarmory' and card.bg._themeBaseColor or tokens.card)
  ns.ThemeSurfaces[card.bg] = true
  ns.ApplyBorder(card, unpack(tokens.cardBorder))
  ns.ThemeBorders[card] = {role='cardBorder', alpha=tokens.cardBorder[4]}
  return card
end

local function ApplyThemeBorder(frame, role)
  local tokens = ThemeTokens()
  local color = tokens[role] or tokens.border
  ns.ApplyBorder(frame, unpack(color))
  ns.ThemeBorders[frame] = {role=role, alpha=color[4]}
end

-- ColorPicker changes are preview-only until the user presses Apply.
local function OpenCustomColorPicker(onChanged)
  if not ColorPickerFrame or not ColorPickerFrame.SetupColorPickerAndShow then return end
  local manager = ns.ThemeManager
  local pending = manager:GetPending()
  local previous = {unpack(pending.customColor)}
  ColorPickerFrame:SetupColorPickerAndShow({
    r = previous[1], g = previous[2], b = previous[3], hasOpacity = false,
    swatchFunc = function()
      local r, g, b = ColorPickerFrame:GetColorRGB()
      pending.customColor = {r, g, b}
      pending.accentMode = 'custom'
      if onChanged then onChanged() end
    end,
    cancelFunc = function()
      pending.customColor = {unpack(previous)}
      if onChanged then onChanged() end
    end
  })
end

-- Confirmed reset changes the live configuration, not stored profile definitions.
-- Module ownership changes may still require a user-initiated reload.
StaticPopupDialogs['ARMORY_RESET_ALL_CONFIRM'] = {
  text = 'Reset Armory settings to defaults? This enables all implemented modules, restores the Modern Armory theme and Blizzard-default positions. Saved profiles and cached inventory remain intact. You may need to reload the UI manually for module ownership changes.',
  button1 = 'Reset Everything', button2 = 'Cancel',
  OnAccept = function()
    if InCombatLockdown and InCombatLockdown() then return end
    ArmoryPrototypeDB = ArmoryPrototypeDB or {}
    local db = ArmoryPrototypeDB
    if ns.ProfileManager and ns.ProfileManager.ApplyProfile then
      if ns.ModuleManager then ns.ModuleManager:ResetDefaults() end
      local ok, message = ns.ProfileManager:ApplyProfile('Default')
      if not ok then
        print('Armory: could not restore defaults: ' .. tostring(message))
        return
      end
      if ns.BankWindow and ns.BankWindow.ApplyLayoutSettings then
        ns.BankWindow:ApplyLayoutSettings()
      end
    else
      if ns.ModuleManager then ns.ModuleManager:ResetDefaults() end
      if ns.ScaleManager then ns.ScaleManager:ResetAllToDefaults() end
      db.layouts = {}
    end
    db.windowPos = nil
    db.bankWindowPos = nil
    db.layoutGrid = nil
    db.statBars = {}
    db.priorityMode = 'recommended'
    db.showTrueStats = false
    db.questTracker = type(db.questTracker) == 'table' and db.questTracker or {}
    db.questTracker.preferredEngine = 'blizzard'
    db.questTracker.failedEngine = nil
    db.questTracker.failureReason = nil
    db.questTracker.recoveryPending = nil
    db.questTracker.retryPending = nil
    db.minimapModule = {
      locked = true, drawerEnabled = true, drawerAutoCollect = true, shape = 'Circle',
    }
    if ns.ApplySettingsSnapshot then
      ns.ApplySettingsSnapshot({
        theme = 'modernarmory', accentMode = 'class', customColor = {0.85, 0.67, 0.32},
        factionEmblem = true, showMinimap = true, showGameMenu = true,
      })
    end
    db.settings = db.settings or {}
    db.settings.theme = 'Modern Armory'
    db.settings.accentMode = 'class'
    db.settings.customColor = {0.85,0.67,0.32}
    db.settings.settingsX,db.settings.settingsY = 0,0
    if ns.ThemeManager then ns.ThemeManager:DiscardPreview();ns.ThemeManager:Refresh() end
    if ns.MinimapModule then
      if ns.MinimapModule.ResetPosition then ns.MinimapModule:ResetPosition() end
      if ns.MinimapModule.RefreshAppearance then ns.MinimapModule:RefreshAppearance() end
    end
    if ns.ButtonDrawer then ns.ButtonDrawer:Refresh() end
    if ns.QuestTrackerController then ns.QuestTrackerController:Initialize() end
    if ns.UpdateMinimapButtonVisibility then ns.UpdateMinimapButtonVisibility() end
    print('Armory: defaults saved. Reload the UI manually when out of combat to finish module ownership changes.')
  end,
  timeout = 0, whileDead = true, hideOnEscape = true, preferredIndex = 3,
}

StaticPopupDialogs['ARMORY_RESET_PROFILE_CONFIRM'] = {
  text = 'Reset profile "%s" to its default module preferences and layout?',
  button1 = 'Reset Profile', button2 = 'Cancel',
  OnAccept = function(_, name)
    if not ns.ProfileManager then return end
    local ok, message = ns.ProfileManager:ResetProfile(name, true)
    if not ok then
      print('Armory Profiles: ' .. tostring(message))
    elseif ns.OpenSettingsPage then
      ns.OpenSettingsPage('General', 'Profiles')
    end
  end,
  timeout = 0, whileDead = true, hideOnEscape = true, preferredIndex = 3,
}

local function Build()
  if ns.settingsWindow then return ns.settingsWindow end
  ns.InitSettings()

  local frame = CreateFrame('Frame', 'ArmoryPrototypeSettingsWindow', UIParent)
  table.insert(UISpecialFrames, 'ArmoryPrototypeSettingsWindow')
  ns.settingsWindow = frame
  local footer, resetButton, closeFooter, resetPageFooter, applyFooter
  local navScroll, navChild, navPool, close
  local preferredWidth, preferredHeight = 1120, 820
  local artOverhang = 6
  local canvasLeft, canvasTop = 248, 92
  -- Register Settings with the Universal Scale Manager.
  if ns.ScaleManager then
    ns.ScaleManager:RegisterFrame('Settings', frame)
  end
  frame:SetSize(preferredWidth, preferredHeight)
  frame:SetResizable(true)
  frame:SetPoint('CENTER', UIParent, 'CENTER', ns.GetSetting('settingsX'), ns.GetSetting('settingsY'))
  if ns.LayoutManager then ns.LayoutManager:Register('Settings',frame) end
  frame:SetMovable(true)
  frame:EnableMouse(true)
  frame:RegisterForDrag('LeftButton')
  frame:SetClampedToScreen(true)
  frame:SetScript('OnDragStart', frame.StartMoving)
  frame:SetScript('OnDragStop', function(self)
    self:StopMovingOrSizing()
    local x, y = self:GetCenter()
    local px, py = UIParent:GetCenter()
    if x and px then
      ns.SetSetting('settingsX', math.floor(x - px))
      ns.SetSetting('settingsY', math.floor(y - py))
    end
  end)

  ns.EnableWindowFocus(frame)

  -- Outer obsidian frame + 1px gold rim
  local background = Block(frame, 0, 0, 1040, 760, 0.055, 0.062, 0.072, 0.97, 'background')
  ApplyThemeBorder(frame, 'windowBorder')

  -- Header bar + full-width divider line
  local header = Block(frame, 1, -1, 1038, 72, 0.075, 0.082, 0.095, 0.98, 'header')
  frame.accentLine = Block(frame, 1, -73, 958, 1, 0.56, 0.44, 0.22, 0.95)

  -- Left Sidebar & Main Content Backdrop Panels
  local sidebar = Block(frame, 1, -74, 224, 602, 0.065, 0.072, 0.084, 0.96, 'sidebar')
  local sidebarDivider = Block(frame, 225, -74, 1, 602, 0.28, 0.25, 0.19, 0.85, 'divider')
  local contentBackground = Block(frame, 226, -74, 813, 602, 0.078, 0.086, 0.098, 0.96, 'content')

  -- Footer bar + top divider line
  local footerDivider = Block(frame, 1, -676, 1038, 1, 0.28, 0.25, 0.19, 0.85, 'divider')
  local footerBackground = Block(frame, 1, -677, 1038, 82, 0.062, 0.068, 0.078, 0.98, 'footer')

  local contentScroll = CreateFrame('ScrollFrame', nil, frame, 'UIPanelScrollFrameTemplate')
  contentScroll:SetPoint('TOPLEFT', 226, -74)
  contentScroll:SetPoint('BOTTOMRIGHT', -32, 108)
  contentScroll:EnableMouseWheel(true)
  local contentChild = CreateFrame('Frame', nil, contentScroll)
  contentChild:SetSize(782, 602)
  contentScroll:SetScrollChild(contentChild)
  -- Keep existing page coordinates while the viewport excludes navigation and chrome.
  local content = CreateFrame('Frame', nil, contentChild)
  content:SetPoint('TOPLEFT', -canvasLeft, canvasTop)
  content:SetSize(1040, 760)
  frame.contentScroll, frame.contentCanvas = contentScroll, content

  local horizontalScroll = CreateFrame('Slider', nil, frame)
  horizontalScroll:SetPoint('TOPLEFT', contentScroll, 'BOTTOMLEFT', 0, -6)
  horizontalScroll:SetPoint('TOPRIGHT', contentScroll, 'BOTTOMRIGHT', 0, -6)
  horizontalScroll:SetHeight(12)
  horizontalScroll:SetOrientation('HORIZONTAL')
  horizontalScroll:SetMinMaxValues(0, 0)
  horizontalScroll:SetValueStep(1)
  local scrollTrack = horizontalScroll:CreateTexture(nil, 'BACKGROUND')
  scrollTrack:SetAllPoints()
  scrollTrack._themeRole = 'button'
  ns.ThemeSurfaces[scrollTrack] = true
  SetColor(scrollTrack, ThemeTokens().button)
  local scrollThumb = horizontalScroll:CreateTexture(nil, 'ARTWORK')
  scrollThumb:SetSize(32, 12)
  scrollThumb._themeRole = 'accentText'
  ns.ThemeSurfaces[scrollThumb] = true
  SetColor(scrollThumb, ThemeTokens().accentText)
  horizontalScroll:SetThumbTexture(scrollThumb)
  horizontalScroll:SetScript('OnValueChanged', function(_, value)
    contentScroll:SetHorizontalScroll(value)
  end)
  horizontalScroll:Hide()
  frame.contentHorizontalScroll = horizontalScroll

  local function UpdateContentLayout(reset)
    local top, left = content:GetTop(), content:GetLeft()
    if not top or not left then return end
    local height, width = contentScroll:GetHeight(), contentScroll:GetWidth()
    local function measure(widget)
      if widget:IsShown() then
        local bottom, right = widget:GetBottom(), widget:GetRight()
        if bottom then height = math.max(height, top - bottom - canvasTop + 20) end
        if right then width = math.max(width, right - left - canvasLeft + 20) end
        if widget.GetChildren then
          local scrollChild = widget:GetObjectType() == 'ScrollFrame' and widget:GetScrollChild()
          for _, child in ipairs({widget:GetChildren()}) do
            if child ~= scrollChild then measure(child) end
          end
          for _, region in ipairs({widget:GetRegions()}) do measure(region) end
        end
      end
    end
    for _, child in ipairs({content:GetChildren()}) do measure(child) end
    for _, region in ipairs({content:GetRegions()}) do measure(region) end
    contentChild:SetSize(width, height)
    contentScroll:UpdateScrollChildRect()
    local maxVertical = math.max(0, height - contentScroll:GetHeight())
    local maxHorizontal = math.max(0, width - contentScroll:GetWidth())
    contentScroll.ScrollBar:SetShown(maxVertical > 0)
    contentScroll:SetVerticalScroll(reset and 0 or math.min(contentScroll:GetVerticalScroll(), maxVertical))
    horizontalScroll:SetMinMaxValues(0, maxHorizontal)
    horizontalScroll:SetValue(reset and 0 or math.min(contentScroll:GetHorizontalScroll(), maxHorizontal))
    horizontalScroll:SetShown(maxHorizontal > 0)
  end
  contentScroll:SetScript('OnMouseWheel', function(self, delta)
    if IsShiftKeyDown and IsShiftKeyDown() then
      local _, maximum = horizontalScroll:GetMinMaxValues()
      horizontalScroll:SetValue(math.max(0, math.min(maximum, self:GetHorizontalScroll() - delta * 40)))
    else
      local maximum = math.max(0, contentChild:GetHeight() - self:GetHeight())
      self:SetVerticalScroll(math.max(0, math.min(maximum, self:GetVerticalScroll() - delta * 40)))
    end
  end)

  local function UpdateChrome(width, height)
    -- The supplied Settings artwork contains dividers at these relative positions.
    local sidebarWidth = (width + artOverhang * 2) * (371 / 1536) - artOverhang
    local headerHeight = (height + artOverhang * 2) * (127 / 1024) - artOverhang
    local footerHeight = (height + artOverhang * 2) * (104 / 1024) - artOverhang
    local bodyHeight = math.max(1, height - headerHeight - footerHeight)
    background:SetSize(width, height)
    header:SetSize(width - 2, headerHeight - 1)
    frame.accentLine:ClearAllPoints()
    frame.accentLine:SetPoint('TOPLEFT', 1, -headerHeight)
    frame.accentLine:SetWidth(width - 2)
    sidebar:ClearAllPoints()
    sidebar:SetPoint('TOPLEFT', 1, -headerHeight)
    sidebar:SetSize(sidebarWidth - 1, bodyHeight)
    sidebarDivider:ClearAllPoints()
    sidebarDivider:SetPoint('TOPLEFT', sidebarWidth, -headerHeight)
    sidebarDivider:SetHeight(bodyHeight)
    contentBackground:ClearAllPoints()
    contentBackground:SetPoint('TOPLEFT', sidebarWidth + 1, -headerHeight)
    contentBackground:SetSize(width - sidebarWidth - 2, bodyHeight)
    footerDivider:ClearAllPoints()
    footerDivider:SetPoint('BOTTOMLEFT', 1, footerHeight)
    footerDivider:SetWidth(width - 2)
    footerBackground:ClearAllPoints()
    footerBackground:SetPoint('BOTTOMLEFT', 1, 1)
    footerBackground:SetSize(width - 2, footerHeight - 1)
    contentScroll:ClearAllPoints()
    contentScroll:SetPoint('TOPLEFT', sidebarWidth + 16, -headerHeight - 14)
    contentScroll:SetPoint('BOTTOMRIGHT', -32, footerHeight + 20)

    if frame.title then
      frame.title:ClearAllPoints()
      frame.title:SetPoint('TOP', frame, 'TOP', 0, -math.max(4, (headerHeight - 20) / 2))
    end
    if close then
      close:ClearAllPoints()
      close:SetPoint('TOPRIGHT', -18, -math.max(2, (headerHeight - 26) / 2))
    end
    if navScroll and navChild then
      local navWidth = math.max(1, sidebarWidth - 40)
      local childWidth = math.max(1, navWidth - 22)
      navScroll:ClearAllPoints()
      navScroll:SetPoint('TOPLEFT', 20, -headerHeight - 12)
      navScroll:SetPoint('BOTTOMLEFT', 20, footerHeight + 10)
      navScroll:SetWidth(navWidth)
      navChild:SetWidth(childWidth)
      for _, item in pairs(navPool or {}) do
        local itemWidth = math.max(1, childWidth - (item.navKind == 'sub' and 18 or 0))
        item:SetWidth(itemWidth)
        item.caption:SetWidth(math.max(1, itemWidth - (item.navKind == 'sub' and 12 or 26)))
      end
      navScroll:UpdateScrollChildRect()
      local maxScroll = math.max(0, navChild:GetHeight() - navScroll:GetHeight())
      navScroll:SetVerticalScroll(math.min(navScroll:GetVerticalScroll(), maxScroll))
    end
    if resetButton and closeFooter and applyFooter and resetPageFooter then
      local inset = math.max(18, (width + artOverhang * 2) * (110 / 1536) - artOverhang + 8)
      local factor = math.min(1, math.max(0, (width - inset * 2 - 26) / 485))
      local bottom = math.max(2, math.min(13, footerHeight - 32))
      resetButton:SetWidth(190 * factor)
      resetPageFooter:SetWidth(105 * factor)
      applyFooter:SetWidth(95 * factor)
      closeFooter:SetWidth(95 * factor)
      resetButton:ClearAllPoints()
      resetButton:SetPoint('BOTTOMLEFT', frame, 'BOTTOMLEFT', inset, bottom)
      closeFooter:ClearAllPoints()
      closeFooter:SetPoint('BOTTOMRIGHT', -inset, bottom)
      if footer then
        local available = width - inset - resetButton:GetWidth() - 12 - inset
          - closeFooter:GetWidth() - applyFooter:GetWidth() - resetPageFooter:GetWidth() - 28
        footer:SetShown(available >= 80)
        if available >= 80 then footer:SetWidth(math.min(430, available)) end
      end
    end
    UpdateContentLayout(false)
  end

  local function FitWindow()
    local scale = frame:GetScale()
    local maxWidth, maxHeight = UIParent:GetWidth() / scale - 16, UIParent:GetHeight() / scale - 16
    local width = math.min(preferredWidth, maxWidth)
    local height = math.min(preferredHeight, maxHeight)
    frame:SetResizeBounds(math.min(540, maxWidth), math.min(400, maxHeight), maxWidth, maxHeight)
    frame:SetSize(width, height)
    UpdateChrome(width, height)
  end
  frame:HookScript('OnSizeChanged', function(_, width, height)
    UpdateChrome(width, height)
  end)
  frame:RegisterEvent('DISPLAY_SIZE_CHANGED')
  frame:RegisterEvent('UI_SCALE_CHANGED')
  frame:SetScript('OnEvent', FitWindow)
  frame:HookScript('OnShow', FitWindow)
  hooksecurefunc(frame, 'SetScale', FitWindow)
  FitWindow()

  -- Theme art overlays the existing flat background blocks, not interactive controls.
  -- It is created once and its texture path is updated on Apply.
  frame.themeBackground = frame:CreateTexture(nil, 'BACKGROUND', nil, 7)
  frame.themeBackground:SetPoint('TOPLEFT', frame, 'TOPLEFT', -artOverhang, artOverhang)
  frame.themeBackground:SetPoint('BOTTOMRIGHT', frame, 'BOTTOMRIGHT', artOverhang, -artOverhang)
  if ns.ThemeManager then
    frame.themeBackground:SetTexture(ns.ThemeManager:GetTexture('Settings'))
  end

  -- Top-Left Header Title
  frame.title = Label(frame, 'ARMORY SETTINGS', 20, 0.92, 0.82, 0.56)
  frame.title:SetPoint('TOP', frame, 'TOP', 0, -30)

  local subtitle = Label(frame, 'Armory Prototype', 11, 0.78, 0.76, 0.72)
  subtitle:Hide() -- Keep the ornamental header uncluttered.

  close = StyledButton(frame, 'X', 30, 26, false, function() frame:Hide() end)
  close:SetPoint('TOPRIGHT', -18, -22)

  -- Explicit, confirmed reset. Never deletes profiles, caches or history.
  resetButton = StyledButton(frame, 'Reset to Defaults', 190, 28, false, function()
    if InCombatLockdown and InCombatLockdown() then
      print('Armory: reset unavailable during combat.')
      return
    end
    StaticPopup_Show('ARMORY_RESET_ALL_CONFIRM')
  end)
  resetButton:SetPoint('BOTTOMLEFT', frame, 'BOTTOMLEFT', 17, 48)


  -- Content Header
  local pageTitle = Label(content, 'Stat Priority', 22, 0.95, 0.93, 0.88)
  pageTitle:SetPoint('TOPLEFT', 248, -92)

  local info = Label(content, '', 12, 0.78, 0.77, 0.73)
  info:SetPoint('TOPLEFT', 248, -120)
  info:SetWidth(685)
  info:SetJustifyH('LEFT')

  local headerDivider = Block(content, 248, -142, 688, 1, 0.26, 0.24, 0.19, 0.80, 'subtleDivider')

  -- ============================================================
  -- BUG CATCHER: SCROLLABLE ERROR DETAILS VIEWER
  -- ============================================================
  local errorViewer = CreateFrame('Frame', 'ArmoryPrototypeErrorViewer', UIParent)
  table.insert(UISpecialFrames, 'ArmoryPrototypeErrorViewer')
  errorViewer:SetSize(650, 450)
  errorViewer:SetPoint('CENTER')
  errorViewer:SetFrameStrata('FULLSCREEN_DIALOG')
  errorViewer:SetToplevel(true)
  errorViewer:SetMovable(true)
  errorViewer:EnableMouse(true)
  errorViewer:RegisterForDrag('LeftButton')
  errorViewer:SetClampedToScreen(true)
  errorViewer:SetScript('OnDragStart', errorViewer.StartMoving)
  errorViewer:SetScript('OnDragStop', errorViewer.StopMovingOrSizing)

  local viewerBackground = errorViewer:CreateTexture(nil, 'BACKGROUND')
  viewerBackground:SetAllPoints()
  viewerBackground:SetColorTexture(0.055, 0.065, 0.075, 0.98)
  ns.ApplyBorder(errorViewer, 0.56, 0.44, 0.22, 0.95)

  local viewerTitle = Label(errorViewer, 'ERROR DETAILS', 18, 0.92, 0.82, 0.56)
  viewerTitle:SetPoint('TOPLEFT', 20, -20)

  local viewerClose = StyledButton(errorViewer, 'Close', 85, 26, false, function() errorViewer:Hide() end)
  viewerClose:SetPoint('TOPRIGHT', -15, -15)

  local scrollFrame = CreateFrame('ScrollFrame', nil, errorViewer, 'UIPanelScrollFrameTemplate')
  scrollFrame:SetPoint('TOPLEFT', 20, -65)
  scrollFrame:SetPoint('BOTTOMRIGHT', -45, 55)

  local errorText = CreateFrame('EditBox', nil, scrollFrame)
  errorText:SetMultiLine(true)
  errorText:SetAutoFocus(false)
  errorText:SetFontObject(ChatFontNormal)
  errorText:SetTextColor(0.95, 0.92, 0.85)
  errorText:SetWidth(565)
  errorText:SetHeight(330)
  errorText:EnableMouse(true)

  local measureText = errorText:CreateFontString(nil, 'ARTWORK', 'ChatFontNormal')
  measureText:SetWidth(565)
  measureText:Hide()

  scrollFrame:SetScrollChild(errorText)

  errorText:SetScript('OnTextChanged', function(self)
    measureText:SetText(self:GetText() or '')
    self:SetHeight(math.max(330, measureText:GetStringHeight() + 30))
    scrollFrame:UpdateScrollChildRect()
  end)

  errorText:SetScript('OnEscapePressed', function() errorViewer:Hide() end)

  local selectAll = StyledButton(errorViewer, 'Select All', 110, 26, false, function()
    errorText:SetFocus()
    errorText:HighlightText()
  end)
  selectAll:SetPoint('BOTTOMLEFT', 20, 15)

  local copyHint = Label(errorViewer, 'Select All, then press Ctrl+C to copy.', 11, 0.75, 0.74, 0.70)
  copyHint:SetPoint('BOTTOMLEFT', 145, 22)

  local function ShowErrorDetails(entry)
    if not entry then return end
    local details =
      'Module: ' .. tostring(entry.module) ..
      '\nOccurrences: ' .. tostring(entry.count) ..
      '\nFirst Seen: ' .. tostring(entry.firstSeen) ..
      '\nLast Seen: ' .. tostring(entry.lastSeen) ..
      '\n\nERROR MESSAGE / STACK TRACE:\n\n' ..
      tostring(entry.message)

    errorText:SetText(details)
    errorText:ClearFocus()
    errorText:SetCursorPosition(0)
    scrollFrame:SetVerticalScroll(0)
    errorViewer:Show()
  end

  errorViewer:Hide()
  frame:HookScript('OnHide', function() errorViewer:Hide() end)

  -- Appearance preview swatch
  local previewTitle = Label(content, '', 12, 0.86, 0.72, 0.42)
  previewTitle:SetPoint('TOPLEFT', 248, -162)
  frame.accentPreview = Block(content, 248, -186, 54, 24, 0.86, 0.67, 0.32, 1)
  local accentText = Label(content, 'Active accent preview', 12, 0.86, 0.84, 0.78)
  accentText:SetPoint('LEFT', frame.accentPreview, 'RIGHT', 12, 0)

  -- Reusable live-preview panel: only this changes before Apply.
  local livePreview = content:CreateTexture(nil, 'ARTWORK')
  livePreview:SetPoint('TOPLEFT', content, 'TOPLEFT', 500, -228)
  livePreview:SetSize(420, 290)
  livePreview:Hide()
  local livePreviewLabel = Label(content, 'MINIMAP ART PREVIEW', 12, 0.95, 0.78, 0.43)
  livePreviewLabel:SetPoint('BOTTOMLEFT', livePreview, 'TOPLEFT', 0, 8)
  livePreviewLabel:Hide()
  local livePreviewCaption = Label(content, '', 12, 0.91, 0.86, 0.78)
  livePreviewCaption:SetPoint('TOPLEFT', livePreview, 'BOTTOMLEFT', 0, -10)
  livePreviewCaption:SetWidth(425)
  livePreviewCaption:Hide()
  local pendingNotice = Label(content, '', 12, 1, 0.72, 0.45)
  pendingNotice:SetPoint('TOPLEFT', 500, -570)
  pendingNotice:Hide()

  -- Reuse top-level page buttons instead of allocating a new frame on each Render.
  local dynamicWidgets = {}
  local function RegisterWidget(w)
    if w:GetParent() == frame then
      w:SetParent(content)
      for index = 1, w:GetNumPoints() do
        local point, relative, relativePoint, x, y = w:GetPoint(index)
        if relative == frame then w:SetPoint(point, content, relativePoint, x, y) end
      end
    end
    dynamicWidgets[#dynamicWidgets + 1] = w
    return w
  end
  local controls = ns.SettingsControls.CreateFactory(content, RegisterWidget)
  local AddButton, AddToggle = controls.CreateAction, controls.CreateToggle
  local AddMenu, AddChoice, AddNumber = controls.CreateMenu, controls.CreateChoice, controls.CreateSlider
  local AddDropdown = controls.CreateDropdown
  local function ClearControls()
    for _, widget in ipairs(dynamicWidgets) do widget:Hide(); widget:SetParent(nil) end
    wipe(dynamicWidgets)
    controls.Reset()
  end

  -- ============================================================
  -- STAT PRIORITY PAGE (MODERN ARMORY LAYOUT + DRAG & ARROWS)
  -- ============================================================
  local function RenderStatPriority(subpage, RenderFn)
    previewTitle:SetText('')
    frame.accentPreview:Hide()
    accentText:Hide()
    local specIndex = GetSpecialization()
    local specID, specName, specIcon
    if specIndex then
      specID, specName, _, specIcon = GetSpecializationInfo(specIndex)
    end
    specID = specID or 0
    specName = specName or 'No Specialization'

    info:SetText('Choose how secondary stats are ordered on your character sheet.')

    local specCard = RegisterWidget(CreateCard(frame, 248, -154, 688, 44, 0.095, 0.105, 0.12))
    local iconTex = specCard:CreateTexture(nil, 'ARTWORK')
    iconTex:SetSize(30, 30)
    iconTex:SetPoint('LEFT', 8, 0)
    iconTex:SetTexture(specIcon or 'Interface\\Icons\\INV_Misc_QuestionMark')
    local iconFrame = CreateFrame('Frame', nil, specCard)
    iconFrame:SetAllPoints(iconTex)
    ns.ApplyBorder(iconFrame, 0.55, 0.44, 0.24, 0.9)
    local specLabel = Label(specCard, 'Current specialization: |cffffffff' .. tostring(specName) .. '|r', 13, 0.85, 0.83, 0.78)
    specLabel:SetPoint('LEFT', iconTex, 'RIGHT', 12, 0)

    ArmoryPrototypeDB = ArmoryPrototypeDB or {}
    local priorityMode = ArmoryPrototypeDB.priorityMode or 'recommended'
    local segContainer = RegisterWidget(CreateCard(frame, 482, -210, 222, 30, 0.065, 0.072, 0.082))
    local recBtn = StyledButton(segContainer, 'Recommended', 109, 26, false, function()
      ArmoryPrototypeDB.priorityMode = 'recommended'
      if ns.panel and ns.panel:IsShown() then ns.Refresh() end
      RenderFn('Stat Priority', 'Recommended')
    end)
    recBtn:SetPoint('LEFT', 2, 0)
    recBtn:SetSelected(priorityMode == 'recommended')
    local cusBtn = StyledButton(segContainer, 'Custom', 109, 26, false, function()
      ArmoryPrototypeDB.priorityMode = 'custom'
      ns.CurrentOrder()
      if ns.panel and ns.panel:IsShown() then ns.Refresh() end
      RenderFn('Stat Priority', 'Custom Priority')
    end)
    cusBtn:SetPoint('RIGHT', -2, 0)
    cusBtn:SetSelected(priorityMode == 'custom')
    RegisterWidget(Block(frame, 248, -248, 688, 1, 0.24, 0.22, 0.18, 0.75))

    local recCard = RegisterWidget(CreateCard(frame, 248, -258, 688, 68, 0.085, 0.095, 0.11))
    local recHeader = Label(recCard, 'RECOMMENDED ORDER', 11, 0.86, 0.72, 0.42)
    recHeader:SetPoint('TOPLEFT', 14, -10)
    local recommended = ns.DefaultOrder()
    local recOrderText = Label(recCard, table.concat(recommended, '  >  '), 13, 0.95, 0.93, 0.88)
    recOrderText:SetPoint('TOPLEFT', 14, -29)
    local recSource = Label(recCard, 'Source: SpecPresets.lua', 10, 0.60, 0.59, 0.56)
    recSource:SetPoint('BOTTOMLEFT', 14, 8)
    local recNote = Label(recCard, 'Specialization preset', 10, 0.60, 0.59, 0.56)
    recNote:SetPoint('BOTTOMRIGHT', -14, 8)

    local customCard = RegisterWidget(CreateCard(frame, 248, -336, 688, 200, 0.085, 0.095, 0.11))
    local customHeader = Label(customCard, 'CUSTOM PRIORITY', 11, 0.86, 0.72, 0.42)
    customHeader:SetPoint('TOPLEFT', 14, -10)
    local customSub = Label(customCard,
      priorityMode == 'custom'
        and 'Drag rows or use the arrows to reorder.'
        or 'Switch to Custom mode above to drag or reorder stats.',
      11, 0.72, 0.71, 0.67)
    customSub:SetPoint('TOPLEFT', 14, -26)
    local order = ns.CurrentOrder()
    local isCustom = (priorityMode == 'custom')
    local rowFrames = {}
    for i = 1, 4 do
      local index = i
      local rowY = -46 - ((i - 1) * 31)
      local rowFrame = CreateFrame('Button', nil, customCard)
      rowFrame:SetPoint('TOPLEFT', 14, rowY)
      rowFrame:SetSize(660, 27)
      rowFrame.bg = rowFrame:CreateTexture(nil, 'BACKGROUND')
      rowFrame.bg:SetAllPoints()
      rowFrame.bg:SetColorTexture(isCustom and 0.11 or 0.08, isCustom and 0.12 or 0.09, isCustom and 0.14 or 0.10, 0.95)
      ns.ApplyBorder(rowFrame, isCustom and 0.34 or 0.22, isCustom and 0.31 or 0.20, isCustom and 0.24 or 0.17, 0.85)
      rowFrames[i] = rowFrame

      local grip = Label(rowFrame, '::', 12, isCustom and 0.65 or 0.35, isCustom and 0.63 or 0.34, isCustom and 0.58 or 0.32)
      grip:SetPoint('LEFT', 10, 0)

      local rank = Label(rowFrame, tostring(index), 12, isCustom and 0.90 or 0.50, isCustom and 0.76 or 0.48, isCustom and 0.44 or 0.44)
      rank:SetPoint('LEFT', 34, 0)

      local statText = Label(rowFrame, order[index] or '?', 12, isCustom and 0.95 or 0.55, isCustom and 0.93 or 0.54, isCustom and 0.88 or 0.51)
      statText:SetPoint('LEFT', 58, 0)

      if isCustom then
        rowFrame:RegisterForDrag('LeftButton')
        rowFrame:SetMovable(true)
        rowFrame:SetScript('OnDragStart', function(self)
          self._dragging = true
          self:SetFrameLevel(customCard:GetFrameLevel() + 10)
          ns.ApplyBorder(self, 0.86, 0.67, 0.32, 1)
          self:StartMoving()
        end)
        rowFrame:SetScript('OnDragStop', function(self)
          if not self._dragging then return end
          self._dragging = false
          self:StopMovingOrSizing()
          local _, cy = self:GetCenter()
          local targetIndex = index
          local bestDist = math.huge
          for j, other in ipairs(rowFrames) do
            local _, oy = other:GetCenter()
            if cy and oy then
              local dist = math.abs(cy - oy)
              if dist < bestDist then
                bestDist = dist
                targetIndex = j
              end
            end
          end
          if targetIndex ~= index then
            local moved = table.remove(order, index)
            table.insert(order, targetIndex, moved)
            if ns.panel and ns.panel:IsShown() then ns.Refresh() end
          end
          RenderFn('Stat Priority', 'Custom Priority')
        end)
      end

      local downBtn = StyledButton(rowFrame, 'v', 24, 21, false, function()
        if index < 4 then
          order[index], order[index + 1] = order[index + 1], order[index]
          if ns.panel and ns.panel:IsShown() then ns.Refresh() end
          RenderFn('Stat Priority', 'Custom Priority')
        end
      end)
      downBtn:SetPoint('RIGHT', -6, 0)
      downBtn:SetDisabledState((not isCustom) or index == 4)

      local upBtn = StyledButton(rowFrame, '^', 24, 21, false, function()
        if index > 1 then
          order[index], order[index - 1] = order[index - 1], order[index]
          if ns.panel and ns.panel:IsShown() then ns.Refresh() end
          RenderFn('Stat Priority', 'Custom Priority')
        end
      end)
      upBtn:SetPoint('RIGHT', downBtn, 'LEFT', -4, 0)
      upBtn:SetDisabledState((not isCustom) or index == 1)
    end

    local resetLink = CreateFrame('Button', nil, customCard)
    resetLink:SetPoint('BOTTOMLEFT', 14, 8)
    resetLink:SetSize(185, 18)
    local resetLabel = Label(resetLink, 'Reset custom to recommended', 11,
      isCustom and 0.86 or 0.45,
      isCustom and 0.72 or 0.44,
      isCustom and 0.42 or 0.40)
    resetLabel:SetPoint('LEFT', 0, 0)
    local underline = resetLink:CreateTexture(nil, 'ARTWORK')
    underline:SetPoint('BOTTOMLEFT', resetLabel, 'BOTTOMLEFT', 0, -1)
    underline:SetPoint('BOTTOMRIGHT', resetLabel, 'BOTTOMRIGHT', 0, -1)
    underline:SetHeight(1)
    underline:SetColorTexture(isCustom and 0.86 or 0.45, isCustom and 0.72 or 0.44, isCustom and 0.42 or 0.40, 0.8)
    if isCustom then
      resetLink:SetScript('OnClick', function()
        ArmoryPrototypeDB.orders[specID or 0] = ns.DefaultOrder()
        if ns.panel and ns.panel:IsShown() then ns.Refresh() end
        RenderFn('Stat Priority', 'Custom Priority')
      end)
    else
      resetLink:Disable()
    end

    local previewCard = RegisterWidget(CreateCard(frame, 248, -544, 688, 42, 0.085, 0.095, 0.11))
    local prevHeader = Label(previewCard, 'CUSTOM PREVIEW', 10, 0.86, 0.72, 0.42)
    prevHeader:SetPoint('TOPLEFT', 14, -6)
    local prevChain = Label(previewCard, table.concat(order, '  >  '), 12, 0.94, 0.92, 0.86)
    prevChain:SetPoint('TOPLEFT', 14, -21)
    local noteText = RegisterWidget(Label(frame, 'Saved per specialization. Switching modes preserves your custom order.', 10, 0.68, 0.67, 0.63))
    noteText:SetPoint('TOPLEFT', 252, -591)
  end

  local activeCategory = ns.GetSetting('settingsPage') or 'Stat Priority'
  local activeSubpage = nil
  local RefreshFooter
  local castPreview
  local utilityIndex, utilityKind, utilitySelectedKey = 1, 'item', nil
  local utilityCategoryKey, utilityCategoryEntryKey, utilityAssignmentCategory

  function frame:ShowSharedProfilePrompt(name, onConfirmed)
    if not self.sharedProfileDialog then
      local dialog = CreateFrame('Frame', nil, self)
      dialog:SetSize(510, 205)
      dialog:SetPoint('CENTER', self, 'CENTER')
      dialog:SetFrameStrata('FULLSCREEN_DIALOG')
      dialog:SetFrameLevel(self:GetFrameLevel() + 40)
      dialog:EnableMouse(true)
      local bg = dialog:CreateTexture(nil, 'BACKGROUND')
      bg:SetAllPoints()
      bg:SetColorTexture(.07, .08, .10, .99)
      ns.ApplyBorder(dialog, .86, .67, .32, 1)
      local title = Label(dialog, 'SHARED PROFILE', 16, 1, .76, .42)
      title:SetPoint('TOPLEFT', 18, -17)
      local warning = Label(dialog, '', 12, .92, .88, .80)
      warning:SetPoint('TOPLEFT', 18, -55)
      warning:SetWidth(470)
      warning:SetJustifyH('LEFT')
      dialog.warning = warning
      local edit = StyledButton(dialog, 'Edit Shared', 143, 30, true, function()
        local profileName, confirmed = dialog.profileName, dialog.onConfirmed
        dialog.onConfirmed = nil
        dialog:Hide()
        if confirmed then confirmed(profileName); return end
        local pm = ns.ProfileManager
        local ok, message = pm:SaveCurrentToProfile(profileName, true)
        info:SetText(ok and ('Saved shared profile: ' .. profileName)
          or (message or 'Unable to save shared profile.'))
      end)
      edit:SetPoint('BOTTOMLEFT', 18, 20)
      local copy = StyledButton(dialog, 'Create Duplicate', 143, 30, false, function()
        local profileName = dialog.profileName
        dialog.onConfirmed = nil
        dialog:Hide()
        frame.profileCreateAssign = nil
        ns.OpenSettingsPage('General', 'Profiles')
        frame:ShowProfileNamePrompt('Duplicate', profileName)
      end)
      copy:SetPoint('LEFT', edit, 'RIGHT', 8, 0)
      local cancel = StyledButton(dialog, 'Cancel', 143, 30, false, function()
        dialog.onConfirmed = nil
        dialog:Hide()
      end)
      cancel:SetPoint('LEFT', copy, 'RIGHT', 8, 0)
      dialog:Hide()
      self.sharedProfileDialog = dialog
    end
    local dialog = self.sharedProfileDialog
    local usage = ns.ProfileManager:GetProfileUsage(name)
    dialog.profileName, dialog.onConfirmed = name, onConfirmed
    dialog.originActiveProfile = ns.ProfileManager:GetActiveProfileName()
    dialog.warning:SetText(('"%s" has %d character/spec assignment(s). Saving changes affects all users of this profile.'):format(name, #usage))
    dialog:Show()
  end

  local function Render(category, subpage)
    ns.Pagination.Detach(contentScroll)
    local pageChanged = category ~= activeCategory or subpage ~= activeSubpage
    if frame.sharedProfileDialog and frame.sharedProfileDialog:IsShown()
      and (pageChanged or (ns.ProfileManager and ns.ProfileManager:GetActiveProfileName()
        ~= frame.sharedProfileDialog.originActiveProfile)) then
      frame.sharedProfileDialog.onConfirmed = nil
      frame.sharedProfileDialog:Hide()
    end
    activeCategory = category
    activeSubpage = subpage
    frame.SyncInventoryLayoutDimensions = nil
    ns.SetSetting('settingsPage', category)
      ClearControls()
      if castPreview then castPreview:Hide() end
      livePreview:Hide()
    livePreviewLabel:Hide()
    livePreviewCaption:Hide()
    pendingNotice:Hide()

    pageTitle:SetText(category .. (subpage and ('  /  ' .. subpage) or ''))
    info:SetText('Configuration for ' .. category .. '. Additional controls will be added as each module is implemented.')
    previewTitle:SetText('ACTIVE ACCENT')
    frame.accentPreview:ClearAllPoints()
    frame.accentPreview:SetPoint('TOPLEFT', content, 'TOPLEFT', 248, -186)
    frame.accentPreview:Show()
    accentText:Show()

    if category == 'Quest Tracker' then
      frame.accentPreview:Hide();accentText:Hide()
      previewTitle:SetText('')
      info:SetText('Blizzard Native remains the only active tracker. Armory Custom and appearance controls are disabled until safe tracker suppression and restoration can be verified.')

      local tracker = ns.QuestTrackerController
      local status = tracker and tracker:GetStatus() or {
        preferredEngine = 'blizzard',
        effectiveEngine = 'blizzard',
        engineHealth = 'unavailable',
        recoveryPending = false,
      }
      local function engineLabel(engine)
        return engine == 'armory' and 'Armory Custom' or 'Blizzard Native'
      end
      local card = RegisterWidget(CreateCard(frame, 248, -166, 688, 170))
      local heading = RegisterWidget(Label(card, 'ENGINE STATUS', 11, 0.86, 0.72, 0.42))
      heading:SetPoint('TOPLEFT', 14, -12)
      local details = RegisterWidget(Label(card, '', 12, 0.91, 0.89, 0.82))
      details:SetPoint('TOPLEFT', 14, -36)
      details:SetWidth(650)
      details:SetJustifyH('LEFT')
      details:SetText(
        'Preferred: ' .. engineLabel(status.preferredEngine) ..
        '\nEffective: ' .. engineLabel(status.effectiveEngine) ..
        '\nHealth: ' .. tostring(status.engineHealth) ..
        '\nRecovery pending: ' .. (status.recoveryPending and 'Yes' or 'No') ..
        (status.failureReason and ('\nStatus: ' .. status.failureReason) or '')
      )

      local native = AddButton('Use Blizzard Native', 248, -354, 230, function()
        if tracker then tracker:SetPreferredEngine('blizzard') end
        Render('Quest Tracker', subpage)
      end, true)
      native:SetSelected(status.preferredEngine == 'blizzard')

      local custom = AddButton('Armory Custom (Unavailable)', 494, -354, 250, function() end)
      custom:SetDisabledState(true)

      AddButton('Restore Blizzard Defaults', 248, -402, 230, function()
        if tracker then tracker:RestoreBlizzardDefaults() end
        Render('Quest Tracker', subpage)
      end)

      local retry = AddButton('Retry Preferred Engine', 494, -402, 250, function()
        if tracker then tracker:RetryPreferredEngine() end
        Render('Quest Tracker', subpage)
      end)
      retry:SetDisabledState(status.preferredEngine ~= 'armory')
    elseif category == 'Enhanced QoL' then
      frame.accentPreview:Hide();accentText:Hide();previewTitle:SetText('')
      info:SetText('Enhanced QoL follows Armory styling and uses account-wide preferences. Only enabled, verified features are interactive; remaining enhancements are in development.')
      if subpage == 'General' or subpage == 'Inventory' then
        AddToggle('Durability Warning',ns.GetSetting('qolDurabilityWarning')==true,248,-185,310,function()
          ns.SetSetting('qolDurabilityWarning',not ns.GetSetting('qolDurabilityWarning'))
          if ns.EnhancedQoL then ns.EnhancedQoL:Refresh() end
          Render('Enhanced QoL',subpage)
        end)
        AddToggle('Inventory Capacity',ns.GetSetting('qolInventoryCapacity')==true,248,-238,310,function()
          ns.SetSetting('qolInventoryCapacity',not ns.GetSetting('qolInventoryCapacity'))
          if ns.EnhancedQoL then ns.EnhancedQoL:Refresh() end
          Render('Enhanced QoL',subpage)
        end)
        AddNumber('Durability Threshold (%)',ns.GetSetting('qolWarningThreshold') or 30,0,100,1,248,-291,310,function(value)
          ns.SetSetting('qolWarningThreshold',value)
          if ns.EnhancedQoL then ns.EnhancedQoL:Refresh() end
          Render('Enhanced QoL',subpage)
        end)
        if subpage == 'Inventory' then
          local q = ns.EnhancedQoL
          if q and q.GetMerchantPreferences then
            local p = q:GetMerchantPreferences()
            AddChoice('Auto Repair',p.repairMode or 'off',{{'off','Off'},{'personal','Personal'},{'guild','Guild'}},585,-185,320,function(value)
              q:SetRepairMode(value)
              Render('Enhanced QoL','Inventory')
            end)
            AddToggle('Auto Sell Junk',p.sellGrey==true,585,-238,320,function()
              q:SetSellGrey(q:GetMerchantPreferences().sellGrey~=true)
              Render('Enhanced QoL','Inventory')
            end)
            local help=RegisterWidget(Label(frame,'Blizzard determines junk. Historical Triage protection is not applied. Auto Repair is independent; guild mode never spends personal gold.',11,.84,.76,.59))
            help:SetPoint('TOPLEFT',585,-291)
            help:SetWidth(310)
          end
        end
      else
        local note=RegisterWidget(Label(frame,'This section is reserved for the full integrated QoL implementation; no placeholder controls are active.',12,.85,.78,.65))
        note:SetPoint('TOPLEFT',248,-205)
      end
      -- Integrated QoL additions, no new slash commands.
      local plus=ns.EnhancedQoLPlus
      if plus then
        local p=plus:GetOptions()
        local items={}
        if subpage=='General' then
          items={{'Combat HUD','combatHUD'},{'Combat-only HUD','combatVisibility'},
                 {'Low-space Warning','inventoryWarning'}}
        elseif subpage=='Dungeon' then
          items={{'Cooldown Tracker','cooldowns'},{'Interrupt Indicator','interrupt'},
                 {'Utility Bar','utility'}}
        elseif subpage=='Inventory' then
          items={{'Recent Loot History','recentLoot'},{'Equipment Set Summary','equipmentSets'},
                 {'New Item Tracking','newItemHighlight'}}
        elseif subpage=='Mythic+' then
          items={{'Mythic+ Information','mythic'},{'Death Count','deathCounter'},
                 {'Keystone Level','keystone'},{'Dungeon Objectives','objectives'},
                 {'Party Information','partyUtility'}}
        end
        local x,y=248,-360
        for _,item in ipairs(items) do
          local title,key=item[1],item[2]
          AddToggle(title,p[key]==true,x,y,300,function()
            plus:SetOption(key,not plus:GetOptions()[key])
            Render('Enhanced QoL',subpage)
          end)
          y=y-37
          if y < -565 then x=565;y=-360 end
        end
        if subpage=='Dungeon' then
          local function input(label,key,offset)
            local title=RegisterWidget(Label(frame,label,12,.88,.78,.54))
            title:SetPoint('TOPLEFT',575,offset)
            local box=RegisterWidget(CreateFrame('EditBox',nil,frame,'InputBoxTemplate'))
            box:SetSize(245,25);box:SetPoint('TOPLEFT',575,offset-23)
            box:SetAutoFocus(false)
            local val=plus:GetOptions()[key]
            if type(val)=='table' then
              local ids={};for _,id in ipairs(val) do ids[#ids+1]=tostring(id) end
              box:SetText(table.concat(ids,','))
            else box:SetText(tostring(val or '')) end
            box:SetScript('OnEnterPressed',function(self)
              if key=='interruptSpellID' then
                local id=tonumber(self:GetText())
                if id and id>=0 and id<100000000 then plus:SetOption(key,math.floor(id)) end
              else plus:SetIDs(key,self:GetText()) end
              self:ClearFocus()
            end)
            box:SetScript('OnEscapePressed',function(self) self:ClearFocus() end)
          end
          input('Interrupt spell ID (Enter to save)','interruptSpellID',-365)
          input('Tracked spell IDs, comma separated','trackedSpells',-435)
          input('Utility item IDs, comma separated','utilityItems',-505)
        elseif subpage=='General' then
          AddNumber('Low Space Threshold',p.lowSpace,0,100,1,575,-360,300,function(value)
            plus:SetOption('lowSpace',value)
            Render('Enhanced QoL','General')
          end)
        elseif subpage=='Layout' then
          AddChoice('HUD Preset',p.layoutPreset,{{'Custom','Custom'},{'Dungeon','Dungeon'},{'Raid','Raid'},{'Solo','Solo'},{'Minimal','Minimal'}},248,-365,310,function(value)
            plus:SetOption('layoutPreset',value)
            Render('Enhanced QoL','Layout')
          end)
          local note=RegisterWidget(Label(frame,'Presets currently affect the Enhanced QoL HUD only; other Armory frame positions are unchanged.',11,.86,.77,.59))
          note:SetPoint('TOPLEFT',248,-417);note:SetWidth(590)
        end
      end
    elseif category == 'General' and subpage == 'Layout' then
      frame.accentPreview:Hide();accentText:Hide();previewTitle:SetText('')
      info:SetText('Edit Mode previews movable outlines. Apply saves positions; Cancel restores them.')
      AddButton('Enter Edit Mode',248,-205,230,function()
        if ns.LayoutEditor then ns.LayoutEditor:Open() end
      end)
      AddButton('Apply Layout',248,-252,230,function()
        if ns.LayoutEditor then ns.LayoutEditor:Close(true) end
      end)
      AddButton('Cancel Layout',248,-299,230,function()
        if ns.LayoutEditor then ns.LayoutEditor:Close(false) end
      end)
      local lm=ns.LayoutManager
      if lm then
        local grid=lm:GetGridSettings()
        local function change(key,value)
          lm:SetGridOption(key,value)
          Render('General','Layout')
        end
        AddToggle('Show Grid',grid.show==true,510,-205,290,function()
          change('show',not grid.show)
        end)
        AddMenu(('Grid Box Size: %d px'):format(grid.size),510,-252,290,function(owner)
          if MenuUtil and MenuUtil.CreateContextMenu then
            MenuUtil.CreateContextMenu(owner,function(_,menu)
              for _,size in ipairs({8,16,24,32,48,64,96,128}) do
                menu:CreateButton(size..' px',function() change('size',size) end)
              end
            end)
          else change('size',grid.size>=128 and 8 or math.min(128,grid.size*2)) end
        end)
        AddToggle('Snap to Grid',grid.snap==true,510,-299,290,function()
          change('snap',not grid.snap)
        end)
        AddNumber('Grid Opacity',grid.opacity,.05,.75,.05,510,-346,290,function(value)
          change('opacity',value)
        end)
        AddToggle('Centerlines',grid.centerlines==true,510,-393,290,function()
          change('centerlines',not grid.centerlines)
        end)
      end
      local note=RegisterWidget(Label(frame,'Shortcut: /armoryedit | On-screen bar lets you Apply Moves or Cancel.',12,.85,.79,.68))
      note:SetPoint('TOPLEFT',248,-475)
       elseif category == 'Bags' and subpage == 'Inventory' then
        frame.accentPreview:Hide();accentText:Hide();previewTitle:SetText('')
        local cats=ns.InventoryCategories
        if not cats or not cats.GetLayoutSettings then
          info:SetText('Inventory layout settings are unavailable. Check your TOC.')
        else
          local layout=cats:GetLayoutSettings()
          local pm=ns.ProfileManager
          local profileName=pm and pm.GetActiveProfileName and pm:GetActiveProfileName()
          local profile=pm and pm.Initialize and profileName and pm:Initialize().profiles[profileName]
          local readOnly=not profileName or not profile or profileName=='Default' or (profile and profile.protected)
          local needsSharedConfirmation=profileName and cats.NeedsSharedLayoutConfirmation
            and cats:NeedsSharedLayoutConfirmation(profileName)
          local controlsDisabled=readOnly or needsSharedConfirmation
          local dimensionControls={}
          frame.SyncInventoryLayoutDimensions=function(self,width,height)
            if activeCategory~='Bags' or activeSubpage~='Inventory' then return end
            local function sync(key,value)
              local control=dimensionControls[key]
              if not control then return end
              control.slider.syncingInventoryDimension=true
              control.slider:SetValue(value)
              control.slider.syncingInventoryDimension=nil
              control.valueText:SetText(control.formatter(value))
            end
            sync('windowWidth',width)
            sync('windowHeight',height)
          end
          if needsSharedConfirmation then
            info:SetText('This profile is shared. Confirm below before editing; changes affect all characters assigned to it.')
          else
            info:SetText('Layout changes apply immediately and are saved per editable profile. Existing account-wide dimensions are fallback values; Default is read-only.')
          end
          local function saveOption(key,value)
            local ok,message=cats:SetLayoutOption(key,value)
            if not ok then
              print('Armory: '..tostring(message))
              return false
            end
            if ns.InventoryWindow and ns.InventoryWindow.ApplyLayoutSettings then
              ns.InventoryWindow:ApplyLayoutSettings()
            end
            return true
          end
          local modeLabel=layout.layoutMode=='fixed' and 'Fixed Category Columns'
            or layout.layoutMode=='compact' and 'Compact Category Packing'
            or layout.layoutMode=='rows' and 'Full-Width Rows' or 'Automatic Category Packing'
          local modeButton=AddMenu('Layout Mode: '..modeLabel,248,-158,290,function(owner)
            if MenuUtil and MenuUtil.CreateContextMenu then
              MenuUtil.CreateContextMenu(owner,function(_,root)
                root:CreateButton('Automatic Category Packing',function()
                  if saveOption('layoutMode','automatic') then Render('Bags','Inventory') end
                end)
                root:CreateButton('Fixed Category Columns',function()
                  if saveOption('layoutMode','fixed') then Render('Bags','Inventory') end
                end)
                root:CreateButton('Compact Category Packing',function()
                  if saveOption('layoutMode','compact') then Render('Bags','Inventory') end
                end)
                root:CreateButton('Full-Width Rows',function()
                  if saveOption('layoutMode','rows') then Render('Bags','Inventory') end
                end)
              end)
            else
              local nextMode=layout.layoutMode=='fixed' and 'compact'
                or layout.layoutMode=='compact' and 'rows'
                or layout.layoutMode=='rows' and 'automatic' or 'fixed'
              if saveOption('layoutMode',nextMode) then Render('Bags','Inventory') end
            end
          end)
          modeButton:SetDisabledState(controlsDisabled)
          local qualityButton=AddToggle('Quality Borders',layout.qualityBorders==true,548,-158,180,function()
            if saveOption('qualityBorders',not layout.qualityBorders) then Render('Bags','Inventory') end
          end)
          qualityButton:SetDisabledState(controlsDisabled)
          local snapButton=AddToggle('Snap to Grid',layout.snapToGrid==true,738,-158,198,function()
            if saveOption('snapToGrid',not layout.snapToGrid) then Render('Bags','Inventory') end
          end)
          snapButton:SetDisabledState(controlsDisabled)

          local function addSlider(label,key,minimum,maximum,step,x,y,formatter,disabled)
            local card=RegisterWidget(CreateCard(frame,x,y,332,58,0.095,0.105,0.12))
            local title=Label(card,label,11,0.89,0.87,0.80)
            title:SetPoint('TOPLEFT',10,-6)
            local valueText=Label(card,formatter(layout[key]),11,0.98,0.84,0.58)
            valueText:SetPoint('TOPRIGHT',-10,-6)
            local slider=RegisterWidget(CreateFrame('Slider',nil,card,'OptionsSliderTemplate'))
            slider:SetPoint('TOPLEFT',18,-34)
            slider:SetSize(296,16)
            slider:SetMinMaxValues(minimum,maximum)
            slider:SetValueStep(step)
            if slider.SetObeyStepOnDrag then slider:SetObeyStepOnDrag(true) end
            slider:SetValue(layout[key])
            slider:SetScript('OnValueChanged',function(self,value)
              if self.syncingInventoryDimension then return end
              value=math.floor(value/step+.5)*step
              if saveOption(key,value) then
                valueText:SetText(formatter(slider:GetValue()))
              end
            end)
            if key=='windowWidth' or key=='windowHeight' then
              dimensionControls[key]={slider=slider,valueText=valueText,formatter=formatter}
            end
            if controlsDisabled or disabled then
              slider:Disable()
              slider:SetAlpha(.5)
            end
          end
          addSlider('Fixed Category Columns','fixedCategoryColumns',1,6,1,248,-195,
            function(value)return tostring(value)end,layout.layoutMode~='fixed')
          addSlider('Items per Row','itemsPerRow',1,12,1,590,-195,
            function(value)return tostring(value)end)
          addSlider('Preferred Maximum Category Rows','preferredMaxCategoryRows',1,12,1,248,-265,
            function(value)return tostring(value)end)
          addSlider('Horizontal Category Spacing','horizontalSpacing',0,32,1,590,-265,
            function(value)return value..' px'end)
          addSlider('Vertical Category Spacing','verticalSpacing',0,32,1,248,-335,
            function(value)return value..' px'end)
          addSlider('Item Icon Size','itemSize',24,64,2,590,-335,
            function(value)return value..' px'end)
          addSlider('Item Padding','itemPadding',0,16,1,248,-405,
            function(value)return value..' px'end)
          local hint=RegisterWidget(Label(frame,'Window size: drag the bottom-right corner of the window; the size is saved to this profile when you release the mouse. Category rules live in Bags > Categories. The preferred row count is a soft target; items continue to display and scroll when a category exceeds it.',11,.78,.77,.70))
          hint:SetPoint('TOPLEFT',590,-405)
          hint:SetWidth(332)
          hint:SetJustifyH('LEFT')
          hint:SetWordWrap(true)
          local density=AddChoice('Density',layout.density,{{'normal','Normal'},{'compact','Compact'},{'expanded','Expanded'}},248,-475,200,function(value)
            if saveOption('density',value) then Render('Bags','Inventory') end
          end)
          density:SetDisabledState(controlsDisabled)
          local counts=AddToggle('Category Counts',layout.showCategoryCounts==true,458,-475,220,function()
            if saveOption('showCategoryCounts',not layout.showCategoryCounts) then Render('Bags','Inventory') end
          end)
          counts:SetDisabledState(controlsDisabled)
          local free=AddToggle('Free Space',layout.showFreeSpace==true,688,-475,220,function()
            if saveOption('showFreeSpace',not layout.showFreeSpace) then Render('Bags','Inventory') end
          end)
          free:SetDisabledState(controlsDisabled)
          local grouping=AddMenu('All Items grouping: '..layout.allItemsGrouping,590,-548,300,function(owner)
            local choices={'Expansion','Quality','Type','Item Level','None'}
            local function selectGrouping(value)
              if saveOption('allItemsGrouping',value) then Render('Bags','Inventory') end
            end
            if MenuUtil and MenuUtil.CreateContextMenu then
              MenuUtil.CreateContextMenu(owner,function(_,root)
                for _,value in ipairs(choices) do
                  local choice=value
                  root:CreateButton(choice,function() selectGrouping(choice) end)
                end
              end)
            else
              for index,value in ipairs(choices) do
                if value==layout.allItemsGrouping then
                  selectGrouping(choices[index%#choices+1])
                  return
                end
              end
            end
          end)
          grouping:SetDisabledState(controlsDisabled)
          if needsSharedConfirmation then
            AddButton('Confirm Shared Inventory Layout Editing',248,-548,300,function()
              local ok,message=cats:ConfirmSharedLayoutEditing(profileName)
              if not ok then
                print('Armory: '..tostring(message))
                return
              end
              Render('Bags','Inventory')
            end,true)
          else
            local reset=AddButton('Reset Layout',248,-548,160,function()
              local ok,message=cats:ResetLayout()
              if not ok then
                print('Armory: '..tostring(message))
                return
              end
              if ns.InventoryWindow and ns.InventoryWindow.ApplyLayoutSettings then
                ns.InventoryWindow:ApplyLayoutSettings()
              end
              Render('Bags','Inventory')
            end)
            reset:SetDisabledState(readOnly)
          end
        end
       elseif category == 'Bags' and subpage == 'Recent Items' then
        frame.accentPreview:Hide();accentText:Hide();previewTitle:SetText('')
        local cats,data=ns.InventoryCategories,ns.InventoryData
        if not cats or not data then
          info:SetText('Recent item settings are unavailable.')
        else
          local layout=cats:GetLayoutSettings()
          local pm=ns.ProfileManager
          local profileName=pm and pm.GetActiveProfileName and pm:GetActiveProfileName()
          local profile=pm and pm.Initialize and profileName and pm:Initialize().profiles[profileName]
          local readOnly=not profileName or not profile or profileName=='Default' or profile.protected
          local needsConfirmation=profileName and cats:NeedsSharedLayoutConfirmation(profileName)
          info:SetText('Tracking is account-wide. Indicators and the New Items category are saved per editable profile. Existing untimed history is preserved without a timed indicator.')
          local enabled=data:IsRecentTrackingEnabled()
          AddToggle('Track New Items',enabled,248,-158,230,function()
            local ok,message=data:SetRecentTrackingEnabled(not enabled)
            if not ok then print('Armory: '..tostring(message));return end
            Render('Bags','Recent Items')
          end)
          AddButton('Clear New Item History',488,-158,230,function()
            if not data:AcknowledgeNewItems() then
              print('Armory: No new item history is available to clear.')
            end
            if ns.InventoryWindow then ns.InventoryWindow:Refresh(false,false) end
          end)
          local function saveOption(key,value)
            local ok,message=cats:SetLayoutOption(key,value)
            if not ok then print('Armory: '..tostring(message));return end
            if ns.InventoryWindow then ns.InventoryWindow:Refresh(false,false) end
            Render('Bags','Recent Items')
          end
          local function toggle(label,key,x,y)
            local button=AddToggle(label,layout[key]==true,x,y,230,function()
              saveOption(key,not layout[key])
            end)
            button:SetDisabledState(readOnly or needsConfirmation)
          end
          toggle('NEW Label','recentLabels',248,-205)
          toggle('Recent Highlight','recentHighlight',488,-205)
          toggle('New Items Category','recentCategory',728,-205)
          local durations={60,300,600,1800,3600,86400}
          local duration=AddMenu('Indicator Duration: '..(layout.recentDuration/60)..' min',248,-252,250,function(owner)
            if MenuUtil and MenuUtil.CreateContextMenu then
              MenuUtil.CreateContextMenu(owner,function(_,root)
                for _,seconds in ipairs(durations) do
                  local value=seconds
                  root:CreateButton((value/60)..' minutes',function() saveOption('recentDuration',value) end)
                end
              end)
            else
              local nextDuration=durations[1]
              for index,seconds in ipairs(durations) do
                if seconds>layout.recentDuration then nextDuration=durations[index];break end
              end
              saveOption('recentDuration',nextDuration)
            end
          end)
          duration:SetDisabledState(readOnly or needsConfirmation)
          if needsConfirmation then
            AddButton('Confirm Shared Inventory Layout Editing',248,-300,300,function()
              local ok,message=cats:ConfirmSharedLayoutEditing(profileName)
              if not ok then print('Armory: '..tostring(message));return end
              Render('Bags','Recent Items')
            end,true)
          end
        end
       elseif category == 'Bags' and subpage == 'Item Indicators' then
        frame.accentPreview:Hide();accentText:Hide();previewTitle:SetText('')
        local cats=ns.InventoryCategories
        if not cats then
          info:SetText('Item indicator settings are unavailable.')
        else
          local layout=cats:GetLayoutSettings()
          local pm=ns.ProfileManager
          local profileName=pm and pm.GetActiveProfileName and pm:GetActiveProfileName()
          local profile=pm and pm.Initialize and profileName and pm:Initialize().profiles[profileName]
          local readOnly=not profileName or not profile or profileName=='Default' or profile.protected
          local needsConfirmation=profileName and cats:NeedsSharedLayoutConfirmation(profileName)
          info:SetText('Indicators are profile-owned. E/A/W/Q/J indicate binding type, Warbound, quest class and poor quality; hover an item for full labels. Recent indicators are configured on the Recent Items page.')
          local function toggle(label,key,x,y)
            local button=AddToggle(label,layout[key]==true,x,y,230,function()
              local ok,message=cats:SetLayoutOption(key,not layout[key])
              if not ok then print('Armory: '..tostring(message));return end
              if ns.InventoryWindow then ns.InventoryWindow:Refresh(false,false) end
              Render('Bags','Item Indicators')
            end)
            button:SetDisabledState(readOnly or needsConfirmation)
          end
          toggle('Item Level','indicatorItemLevel',248,-158)
          toggle('Bind on Equip','indicatorBoe',488,-158)
          toggle('Bind on Account','indicatorBoa',728,-158)
          toggle('Warbound','indicatorWarbound',248,-205)
          toggle('Quest Item','indicatorQuest',488,-205)
          toggle('Junk','indicatorJunk',728,-205)
          local unavailable=RegisterWidget(Label(frame,'Equipment-set and upgrade indicators are unavailable: a reliable item-instance match and upgrade source have not been verified.',11,.78,.77,.70))
          unavailable:SetPoint('TOPLEFT',248,-260)
          unavailable:SetWidth(670)
          unavailable:SetWordWrap(true)
          if needsConfirmation then
            AddButton('Confirm Shared Inventory Layout Editing',248,-310,300,function()
              local ok,message=cats:ConfirmSharedLayoutEditing(profileName)
              if not ok then print('Armory: '..tostring(message));return end
              Render('Bags','Item Indicators')
            end,true)
          end
        end
       elseif category == 'Bags' and subpage == 'Item Locations' then
        frame.accentPreview:Hide();accentText:Hide();previewTitle:SetText('')
        local locations=ns.ItemLocations
        if not locations then
          info:SetText('Item location tooltips are unavailable.')
        else
          info:SetText('Account-wide tooltip preferences. Cached storage is labeled and may be outdated; storage is never opened automatically.')
          local opts=locations:GetPreferences()
          local function toggle(label,key,x,y)
            AddToggle(label,opts[key]==true,x,y,260,function()
              local ok,message=locations:SetPreference(key,not opts[key])
              if not ok then print('Armory: '..tostring(message));return end
              Render('Bags','Item Locations')
            end)
          end
          toggle('Item Location Tooltips','enabled',248,-158)
          toggle('Other Characters','otherCharacters',518,-158)
          toggle('Cached Banks','cachedBanks',248,-205)
          toggle('Warband Bank','warband',518,-205)
          toggle('Show Cache Age','showAge',248,-252)
        end
       elseif category == 'Bags' and (subpage == 'Character Bank' or subpage == 'Warband Bank') then
        frame.accentPreview:Hide();accentText:Hide();previewTitle:SetText('')
        local cats=ns.InventoryCategories
        local bankType=subpage=='Warband Bank' and 'Warband' or 'Character'
        if not cats or not cats.GetBankLayoutSettings then
          info:SetText('Bank layout settings are unavailable. Check your TOC.')
        else
          local layout=cats:GetBankLayoutSettings(bankType)
          local pm=ns.ProfileManager
          local profileName=pm and pm.GetActiveProfileName and pm:GetActiveProfileName()
          local profile=pm and pm.Initialize and profileName and pm:Initialize().profiles[profileName]
          local readOnly=not profileName or not profile or profileName=='Default' or (profile and profile.protected)
          local needsSharedConfirmation=profileName and cats.NeedsSharedLayoutConfirmation
            and cats:NeedsSharedLayoutConfirmation(profileName)
          local controlsDisabled=readOnly or needsSharedConfirmation
          info:SetText(needsSharedConfirmation
            and 'This profile is shared. Confirm shared layout editing before changing bank settings.'
            or 'Bank settings apply immediately and are stored separately for the active editable profile.')
          local function change(key,value)
            if controlsDisabled then return end
            if cats:SetBankLayoutOption(bankType,key,value) then
              if ns.BankWindow and ns.BankWindow.ApplyLayoutSettings then
                ns.BankWindow:ApplyLayoutSettings()
              end
              Render('Bags',subpage)
            end
          end
          local modeButton=AddChoice('Layout',layout.layoutMode,{{'fixed','Fixed Columns'},{'automatic','Automatic'}},248,-158,290,function(value)
            change('layoutMode',value)
          end)
          modeButton:SetDisabledState(controlsDisabled)
          AddNumber('Category Columns',layout.fixedCategoryColumns,1,6,1,548,-158,180,function(value)
            change('fixedCategoryColumns',value)
          end):SetDisabledState(controlsDisabled or layout.layoutMode~='fixed')
          AddNumber('Items per Row',layout.itemsPerRow,1,12,1,738,-158,198,function(value)
            change('itemsPerRow',value)
          end):SetDisabledState(controlsDisabled)
          AddNumber('Category Rows',layout.preferredMaxCategoryRows,1,12,1,248,-205,290,function(value)
            change('preferredMaxCategoryRows',value)
          end):SetDisabledState(controlsDisabled)
          AddNumber('Horizontal Spacing',layout.horizontalSpacing,0,32,1,548,-205,180,function(value)
            change('horizontalSpacing',value)
          end):SetDisabledState(controlsDisabled)
          AddNumber('Vertical Spacing',layout.verticalSpacing,0,32,1,738,-205,198,function(value)
            change('verticalSpacing',value)
          end):SetDisabledState(controlsDisabled)
          AddNumber('Icon Size',layout.itemSize,24,64,2,248,-252,290,function(value)
            change('itemSize',value)
          end):SetDisabledState(controlsDisabled)
          AddNumber('Item Padding',layout.itemPadding,0,16,1,548,-252,180,function(value)
            change('itemPadding',value)
          end):SetDisabledState(controlsDisabled)
          AddToggle('Quality Borders',layout.qualityBorders==true,738,-252,198,function()
            change('qualityBorders',not layout.qualityBorders)
          end):SetDisabledState(controlsDisabled)
          AddToggle('Snap to Grid',layout.snapToGrid==true,248,-299,290,function()
            change('snapToGrid',not layout.snapToGrid)
          end):SetDisabledState(controlsDisabled)
          local sizeHint=RegisterWidget(Label(frame,'Resize the bank by dragging its bottom-right corner; size is saved on release.',11,.78,.77,.70))
          sizeHint:SetPoint('TOPLEFT',550,-306)
          AddChoice('Cache Viewing',layout.cacheView,{{'liveOnly','Live Only'},{'cachedAndLive','Live + Cached'}},248,-346,290,function(value)
            change('cacheView',value)
          end):SetDisabledState(controlsDisabled)
          if needsSharedConfirmation then
            AddButton('Confirm Shared Bank Layout Editing',248,-393,300,function()
              if cats:ConfirmSharedLayoutEditing(profileName) then Render('Bags',subpage) end
            end,true)
          else
            local reset=AddButton('Reset Bank Layout',248,-393,220,function()
              if cats:ResetBankLayout(bankType) then
                if ns.BankWindow and ns.BankWindow.ApplyLayoutSettings then ns.BankWindow:ApplyLayoutSettings() end
                Render('Bags',subpage)
              end
            end)
            reset:SetDisabledState(readOnly)
          end
          AddButton('Reset Bank Position',738,-393,198,function()
            if ns.BankWindow and ns.BankWindow.ResetPosition then
              ns.BankWindow:ResetPosition()
            end
          end)
        end
       elseif category == 'Bags' and subpage == 'Bank' then
        frame.accentPreview:Hide();accentText:Hide();previewTitle:SetText('')
        info:SetText('Armory Bank is the primary bank presentation while the Bags module is enabled. Blizzard BankFrame stays active underneath (made transparent, never hidden) so native tab editing, purchases and secure banking keep working. Disable the Bags module or use /armorybank blizzard to restore Blizzard\'s bank.')
        local open=AddButton('Open Armory Bank',248,-175,220,function()
          if ns.BankWindow and ns.BankWindow.Toggle then
            ns.BankWindow:Toggle()
          end
        end)
        open:SetSelected(ns.BankWindow~=nil)
        AddButton('Open Cross-Storage Search',478,-229,260,function()
          if ns.CrossStorageSearch and ns.CrossStorageSearch.Toggle then
            ns.CrossStorageSearch:Toggle()
          end
        end)
        AddButton('Use Blizzard Bank Presentation',478,-175,260,function()
          if ns.BankWindow and ns.BankWindow.SetReplacement then
            ns.BankWindow:SetReplacement(false)
          elseif ns.BankWindow and ns.BankWindow.HideOverlay then
            ns.BankWindow:HideOverlay()
          end
          print('Armory: Blizzard bank presentation restored.')
        end)
        AddButton('Slash Commands: /armorybank',248,-229,490,function()
          info:SetText('/armorybank toggles the Armory Bank. /armorybank armory or blizzard switches bank presentation. The Bags module controls inventory replacement.')
        end)
        local debug=RegisterWidget(Label(frame,'Cross-character cache: use /armorybankdebug for snapshot status.',12,.78,.77,.70))
        debug:SetPoint('TOPLEFT',248,-285)
        local searchInfo=RegisterWidget(Label(frame,'Cached storage views are read-only. Item transactions remain available only through live Inventory and Bank views.',12,.78,.77,.70))
        searchInfo:SetPoint('TOPLEFT',248,-310)
        searchInfo:SetWidth(650)
        searchInfo:SetWordWrap(true)
       elseif category == 'Bags' and subpage == 'Triage' then
        frame.accentPreview:Hide();accentText:Hide();previewTitle:SetText('')
        if not ns.Triage or not ns.Triage.GetPreferences then
          info:SetText('Obsidian Triage is unavailable. Check the TOC load order.')
        else
          local triage=ns.Triage
          local p=triage:GetPreferences()
          info:SetText('Obsidian Triage recommendations and optional economy intelligence. Recommendation-only controls do not sell or move items.')
          local toggleKeys={
            {'Enable Triage','enabled'}, {'Quest Intelligence','quest'},
            {'Profession Intelligence','profession'}, {'Collection Intelligence','collection'},
            {'Account-wide Counts','accountCounts'}, {'Auctionator Integration','auctionator'},
            {'Vendor Comparison','vendorCompare'}, {'Cached-data Warnings','cachedDataWarnings'},
            {'Vendor Safety Safeguards','autoVendorSafeguards'}, {'Decision History','decisionHistory'},
            {'Personal Notes','personalNotes'}
          }
          for index,entry in ipairs(toggleKeys) do
            local key=entry[2]
            local row=math.floor((index-1)/2)
            local column=(index-1)%2
            local x=248+column*360
            local y=-175-row*53
            local button=AddButton(entry[1]..': '..(p[key] and 'ON' or 'OFF'),x,y,330,function()
              triage:SetPreference(key,not triage:GetPreferences()[key])
              Render('Bags','Triage')
            end)
            if key=='enabled' then button:SetSelected(p[key]) end
          end
          local history=RegisterWidget(Label(frame,'Automatic grey selling remains optional and defaults OFF. Triage safeguards default ON and block protected, quest, reservation, set, collectible and unknown unsafe states.',11,.78,.77,.70))
          history:SetPoint('TOPLEFT',248,-550)
          history:SetWidth(650)
          history:SetWordWrap(true)
        end
       elseif category == 'Bags' and subpage == 'Categories' then
        frame.accentPreview:Hide();accentText:Hide();previewTitle:SetText('')
        if ns.BuildCategorySettings then
          ns.BuildCategorySettings({frame=frame,info=info,AddButton=AddButton,Label=Label,
            AddToggle=AddToggle,AddMenu=AddMenu,AddChoice=AddChoice,AddNumber=AddNumber,
            Register=RegisterWidget,StyledButton=StyledButton,Render=Render})
        else
          info:SetText('CategorySettings.lua is not loaded. Check your TOC.')
        end
       elseif category == 'Bags' and subpage == 'Sorting' then
        frame.accentPreview:Hide();accentText:Hide();previewTitle:SetText('')
        info:SetText('Sorting uses Blizzard Cleanup only. Nothing is sorted until you explicitly choose Cleanup.')
        local cleanup=AddButton('Sort Bags Now',248,-175,220,function()
          if InCombatLockdown and InCombatLockdown() then
            print('Armory: Bag sorting is unavailable during combat.')
            return
          end
          if not C_Container or type(C_Container.SortBags)~='function' then
            print('Armory: Blizzard bag sorting is unavailable.')
            return
          end
          local ok,err=pcall(C_Container.SortBags)
          if not ok then
            print('Armory: Bag sorting failed: '..tostring(err))
            return
          end
          print('Armory: Blizzard bag sorting requested.')
        end)
        cleanup:SetSelected(true)
        local db=ArmoryPrototypeDB or {}
        db.sortingSettings=db.sortingSettings or {groupByImmediate=true,autoSort=false}
        AddToggle('Auto-Sort',db.sortingSettings.autoSort==true,478,-175,220,function()
          db.sortingSettings.autoSort=not db.sortingSettings.autoSort
          if db.sortingSettings.autoSort then
            print('Armory: Automatic sorting is disabled; use Sort Bags Now.')
            db.sortingSettings.autoSort=false
          end
          Render('Bags','Sorting')
        end):SetDisabledState(true)
        AddButton('Group By: Apply on selection',248,-222,290,function()
          info:SetText('Category Group By remains preview-based until a safe immediate-save implementation is verified.')
        end)
        local hint=RegisterWidget(Label(frame,'New Items acquisition order and native Cleanup behavior remain unchanged.',12,.78,.77,.70))
        hint:SetPoint('TOPLEFT',248,-268)
       elseif category == 'Action Bars' then
      frame.accentPreview:Hide();accentText:Hide();previewTitle:SetText('')
      local ab=ns.ActionBars
      local function changeBar(action, page)
        local pm=ns.ProfileManager
        local name=pm and pm:GetActiveProfileName()
        if name=='Default' then
          info:SetText('Default is read-only. Duplicate it to change bar settings.')
          return
        end
        local function applyChange()
          if pm and pm:GetActiveProfileName()~=name then
            info:SetText('Active profile changed; bar settings were not changed.')
            return
          end
          local ok,message=action()
          if not ok then info:SetText(message or 'Unable to change bar settings.');return end
          if name then
            local saved,saveMessage=pm:SaveCurrentToProfile(name,true)
            if not saved then info:SetText(saveMessage or 'Unable to save bar settings.');return end
          end
          Render('Action Bars',page)
          if message then info:SetText(message) end
        end
        if name and pm:IsSharedProfile(name) then
          frame:ShowSharedProfilePrompt(name,applyChange)
        else
          applyChange()
        end
      end
      if not ab then info:SetText('Action Bars module not loaded.')
      elseif subpage == 'Hotkeys' then
        info:SetText('Hover-to-bind mode is planned. Binding changes are disabled in this foundation.')
        AddButton('Hotkey Mode: Not Yet Active',248,-210,310,function()end):SetDisabledState(true)
      elseif subpage == 'Stance Bar' then
        local cfg = ab:GetStanceConfig()
        info:SetText('Class forms, stances, stealth, and auras. Drag StanceBar in /armoryedit to move.')
        local function change(key, value)
          changeBar(function() return ab:SetStanceOption(key,value) end,'Stance Bar')
        end
        AddToggle('Enabled',cfg.enabled==true,248,-200,260,function()
          change('enabled', not cfg.enabled)
        end):SetSelected(cfg.enabled)
        AddNumber('Buttons per Row',cfg.perRow or 10,1,10,1,248,-247,260,function(value)
          change('perRow',value)
        end)
        AddNumber('Spacing',cfg.spacing or 4,0,20,1,248,-294,260,function(value)
          change('spacing',value)
        end)
        AddNumber('Scale',cfg.scale or 1,.5,1.5,.1,248,-341,260,function(value)
          change('scale',value)
        end)
        AddButton('Reset Stance Bar', 248, -398, 260, function()
          changeBar(function() return ab:ResetStanceBar() end,'Stance Bar')
        end)
        local note = RegisterWidget(Label(frame, 'Automatically sizes to your class forms (e.g., Bear, Cat, Travel, Moonkin).', 11, .8, .75, .68))
        note:SetPoint('TOPLEFT', 248, -455)
      else
        local barIndex = tonumber((subpage or 'Bar 1'):match('(%d+)')) or 1
        local cfg = ab:GetBarConfig(barIndex)
        local slotStart = (barIndex - 1) * 12 + 1
        local slotEnd = slotStart + 11
        info:SetText(('Experimental Bar %d (Action Slots %d-%d). Drag its outline in /armoryedit to move the whole bar.'):format(barIndex, slotStart, slotEnd))
        local function change(key,value)
          changeBar(function() return ab:SetOption(barIndex,key,value) end,'Bar ' .. barIndex)
        end
        AddToggle('Enabled',cfg.enabled==true,248,-200,260,function()
          change('enabled',not cfg.enabled)
        end):SetSelected(cfg.enabled)
        AddNumber('Buttons',cfg.buttons or 12,1,12,1,248,-247,260,function(value)
          change('buttons',value)
        end)
        AddNumber('Buttons per Row',cfg.perRow or 12,1,12,1,248,-294,260,function(value)
          change('perRow',value)
        end)
        AddNumber('Spacing',cfg.spacing or 4,0,20,1,248,-341,260,function(value)
          change('spacing',value)
        end)
        AddNumber('Scale',cfg.scale or 1,.5,1.5,.1,248,-388,260,function(value)
          change('scale',value)
        end)
        AddButton('Reset Bar ' .. barIndex,248,-445,260,function()
          changeBar(function() return ab:ResetBar(barIndex) end,'Bar ' .. barIndex)
        end)
        local note=RegisterWidget(Label(frame,'Each enabled bar (Bar 1-8) moves independently as a whole unit in /armoryedit.',11,.8,.75,.68))
        note:SetPoint('TOPLEFT',248,-495)
      end


          elseif category == 'Utility Bar' then
        frame.accentPreview:Hide();accentText:Hide();previewTitle:SetText('')
        local utility=ns.UtilityBar
        if not utility then info:SetText('Utility Bar is not loaded.')
        else
          local config=utility:GetConfig()
          local function changeUtility(action,page)
            local pm=ns.ProfileManager
            local name=pm and pm:GetActiveProfileName()
            if name=='Default' then
              info:SetText('Default is read-only. Duplicate it to change Utility Bar settings.')
              return
            end
            local function applyChange()
              if pm and pm:GetActiveProfileName()~=name then
                info:SetText('Active profile changed; Utility Bar settings were not changed.')
                return
              end
              local ok,message=action()
              if not ok then info:SetText(message or 'Unable to change Utility Bar settings.');return end
              Render('Utility Bar',page)
            end
            if name and pm:IsSharedProfile(name) then
              frame:ShowSharedProfilePrompt(name,applyChange)
            else applyChange() end
          end
          info:SetText('Protected button changes wait until combat ends. Enable the module under General > Modules.')
          if subpage=='General' then
            AddToggle('Automatic discovery',config.auto,248,-175,220,function()
              changeUtility(function() return utility:SetOption('auto',not config.auto) end,'General')
            end)
            AddToggle('Discover inventory items',config.items,248,-215,220,function()
              changeUtility(function() return utility:SetOption('items',not config.items) end,'General')
            end)
            AddToggle('Discover mounts',config.mounts,248,-255,220,function()
              changeUtility(function() return utility:SetOption('mounts',not config.mounts) end,'General')
            end)
            AddToggle('Discover toys',config.toys,248,-295,220,function()
              changeUtility(function() return utility:SetOption('toys',not config.toys) end,'General')
            end)
            AddButton('Refresh discovery',248,-345,220,function() utility:Discover();utility:Refresh() end)
            AddToggle('Show empty categories',config.showEmpty==true,510,-175,220,function()
              changeUtility(function() return utility:SetDisplayOption('showEmpty',not config.showEmpty) end,'General')
            end)
            AddButton('Module settings',510,-215,220,function() ns.OpenSettingsPage('General','Modules') end)
          elseif subpage=='Categories' or subpage=='Popups' then
            local categories=utility:GetCategories()
            local selectedCategory
            local categoryChoices={}
            for _,candidate in ipairs(categories) do
              categoryChoices[#categoryChoices+1]={candidate.id,candidate.name}
              if candidate.id==utilityCategoryKey then selectedCategory=candidate end
            end
            selectedCategory=selectedCategory or categories[1]
            utilityCategoryKey=selectedCategory.id
            local settings=selectedCategory.settings
            local members=utility:GetCategoryChoices(selectedCategory.id,true)
            local state=utility:GetCategoryState(selectedCategory.id)
            local categoryIcon=content:CreateTexture(nil,'ARTWORK')
            categoryIcon:SetSize(28,28);categoryIcon:SetPoint('TOPLEFT',content,'TOPLEFT',900,-175)
            categoryIcon:SetTexture(utility:GetCategoryIcon(selectedCategory.id,state.icon));RegisterWidget(categoryIcon)
            info:SetText(('%s | %d discovered | %d eligible | %d usable | %s'):format(
              selectedCategory.name,state.discoveredCount,state.eligibleCount,state.usableCount,
              settings.enabled==false and 'disabled' or 'enabled'))
            if selectedCategory.id=='toys' and utility.ToyCache and utility.ToyCache.completeness=='partial' then
              info:SetText(info:GetText()..' | Partial: Toy Box filters may hide toys.')
            end
            AddDropdown('Category',selectedCategory.id,categoryChoices,248,-175,300,function(value)
              utilityCategoryKey=value;utilityCategoryEntryKey=nil;Render('Utility Bar',subpage)
            end)
            if subpage=='Popups' then
              AddToggle('Enable popup',settings.popup~=false,248,-225,220,function()
                changeUtility(function() return utility:SetCategoryOption(selectedCategory.id,'popup',settings.popup==false) end,subpage)
              end)
              AddDropdown('Direction',settings.direction or 'UP',
                {{'UP','Up'},{'DOWN','Down'},{'LEFT','Left'},{'RIGHT','Right'}},248,-275,220,function(value)
                changeUtility(function() return utility:SetCategoryOption(selectedCategory.id,'direction',value) end,subpage)
              end)
              AddToggle('Automatic priority',settings.automatic~=false,248,-325,220,function()
                changeUtility(function() return utility:SetCategoryOption(selectedCategory.id,'automatic',settings.automatic==false) end,subpage)
              end)
            else
              AddToggle('Category enabled',settings.enabled~=false,570,-175,260,function()
                changeUtility(function() return utility:SetCategoryOption(selectedCategory.id,'enabled',settings.enabled==false) end,subpage)
              end)
              local entries=members
              local entryChoices,entry={},nil
              local entryLabels={}
              local function entryLabel(candidate)
                local k=candidate.kind..':'..candidate.id
                if not entryLabels[k] then
                  entryLabels[k]=('|T%s:16:16:0:0|t %s%s'):format(
                    tostring(utility:GetCategoryIcon(selectedCategory.id,candidate)),utility:GetEntryName(candidate),
                    candidate.usable and '' or ' (unavailable)')
                end
                return entryLabels[k]
              end
              for _,candidate in ipairs(entries) do
                local k=candidate.kind..':'..candidate.id
                entryChoices[#entryChoices+1]={k,entryLabel(candidate)}
                if k==utilityCategoryEntryKey then entry=candidate end
              end
              entry=entry or entries[1]
              utilityCategoryEntryKey=entry and (entry.kind..':'..entry.id) or nil
              if not entry then entryChoices={{'none','No eligible entries'}} end
              local entryDropdown=AddDropdown('Entry',utilityCategoryEntryKey or 'none',entryChoices,248,-220,300,function(value)
                utilityCategoryEntryKey=value;Render('Utility Bar',subpage)
              end)
              if not entry then entryDropdown:SetDisabledState(true) end
              local function changeEntry(action)
                if not entry then info:SetText('Add or discover an entry first.');return end
                changeUtility(function() return action(entry) end,subpage)
              end
              local entryKey=entry and (entry.kind..':'..entry.id)
              local exclude=AddToggle('Exclude entry',entryKey and settings.excluded[entryKey]==true,570,-220,260,function()
                changeEntry(function(e) return utility:SetCategoryExclusion(selectedCategory.id,e.kind,e.id,not settings.excluded[entryKey]) end)
              end)
              if not entry then exclude:SetDisabledState(true) end
              local preferenceChoices={{'auto','Automatic'}}
              for _,candidate in ipairs(entries) do
                local k=candidate.kind..':'..candidate.id
                if not settings.excluded[k] then preferenceChoices[#preferenceChoices+1]={k,entryLabel(candidate)} end
              end
              local function preference(label,option,y)
                local value=settings[option] or 'auto'
                local valid=value=='auto'
                for _,choice in ipairs(preferenceChoices) do if choice[1]==value then valid=true;break end end
                local dropdown=AddDropdown(label,value,preferenceChoices,248,y,300,function(chosen)
                  changeUtility(function()
                    local ok,message=utility:SetCategoryOption(selectedCategory.id,option,chosen~='auto' and chosen or nil)
                    if not ok then return ok,message end
                    if option=='preferred' and chosen=='auto' and settings.automatic==false then
                      return utility:SetCategoryOption(selectedCategory.id,'automatic',true)
                    end
                    return true
                  end,subpage)
                end)
                if not valid then dropdown.label:SetText(label..': Unavailable (saved)') end
              end
              preference('Preferred icon (no action)','preferredIcon',-265)
              preference('Preferred action','preferred',-310)
              if selectedCategory.id=='mounts' then
                AddToggle('Keep last used mount',settings.keepLastUsed==true,570,-265,260,function()
                  changeUtility(function() return utility:SetCategoryOption('mounts','keepLastUsed',settings.keepLastUsed~=true) end,subpage)
                end)
                AddDropdown('Mount source',settings.source or 'favorites',
                  {{'favorites','Favorites Only'},{'all','All Collected'}},570,-400,260,function(value)
                  changeUtility(function() return utility:SetCategoryOption('mounts','source',value) end,subpage)
                end)
              elseif selectedCategory.id=='toys' then
                AddDropdown('Toy source',settings.source or 'favorites',
                  {{'favorites','Favorites Only'},{'all','All Collected (partial)'}},570,-400,260,function(value)
                  changeUtility(function() return utility:SetCategoryOption('toys','source',value) end,subpage)
                end)
              end
              AddToggle('Strongest first',settings.strongestFirst~=false,570,-310,260,function()
                changeUtility(function() return utility:SetCategoryOption(selectedCategory.id,'strongestFirst',settings.strongestFirst==false) end,subpage)
              end)
              local only=AddToggle('Use only in this category',entryKey and config.classificationOverrides[entryKey]==selectedCategory.id,
                248,-355,300,function()
                changeEntry(function(e)
                  local target
                  if config.classificationOverrides[entryKey]~=selectedCategory.id then target=selectedCategory.id end
                  return utility:SetClassificationOverride(target,e.kind,e.id)
                end)
              end)
              if not entry then only:SetDisabledState(true) end
              AddToggle('Show empty category',settings.showEmpty==true,570,-355,260,function()
                changeUtility(function() return utility:SetCategoryOption(selectedCategory.id,'showEmpty',not settings.showEmpty) end,subpage)
              end)
              AddButton('Remove assignment',248,-400,200,function()
                changeEntry(function(e) return utility:SetCategoryEntry(selectedCategory.id,e.kind,e.id,false) end)
              end)
              local input=CreateFrame('EditBox',nil,content,'InputBoxTemplate')
              input:SetSize(200,24);input:SetPoint('TOPLEFT',content,'TOPLEFT',260,-450)
              input:SetAutoFocus(false);RegisterWidget(input)
              AddButton('Create category',480,-445,170,function()
                changeUtility(function() return utility:CreateCategory(input:GetText()) end,subpage)
              end)
            end
          elseif subpage=='Layout' then
            info:SetText('Drag enabled categories to reorder. Protected bar changes wait until combat ends.')
            local categories={}
            for _,entry in ipairs(utility:GetCategories()) do
              if entry.settings.enabled~=false then categories[#categories+1]=entry end
            end
            local scroll=CreateFrame('ScrollFrame',nil,content)
            scroll:SetSize(490,90);scroll:SetPoint('TOPLEFT',content,'TOPLEFT',248,-175);RegisterWidget(scroll)
            local holder=CreateFrame('Frame',nil,scroll)
            holder:SetSize(math.max(490,#categories*110),90);scroll:SetScrollChild(holder)
            local markerFrame=CreateFrame('Frame',nil,holder)
            markerFrame:SetSize(3,68);markerFrame:SetFrameLevel(holder:GetFrameLevel()+20)
            local marker=markerFrame:CreateTexture(nil,'OVERLAY')
            marker:SetAllPoints();marker:SetColorTexture(1,.8,.2,1);markerFrame:Hide()
            local maxOffset=math.max(0,#categories*110-490)
            scroll:SetHorizontalScroll(0)
            AddButton('Scroll left',248,-280,120,function()
              scroll:SetHorizontalScroll(math.max(0,scroll:GetHorizontalScroll()-220))
            end)
            AddButton('Scroll right',378,-280,120,function()
              scroll:SetHorizontalScroll(math.min(maxOffset,scroll:GetHorizontalScroll()+220))
            end)
            for index,entry in ipairs(categories) do
              local card=CreateFrame('Button',nil,holder,'UIPanelButtonTemplate')
              card.utilityCategoryID=entry.id
              card:SetSize(104,68);card:SetPoint('TOPLEFT',holder,'TOPLEFT',(index-1)*110,0)
              local icon=card:CreateTexture(nil,'ARTWORK');icon:SetSize(26,26);icon:SetPoint('TOP',card,'TOP',0,-4)
              local state=utility:GetCategoryState(entry.id)
              icon:SetTexture(utility:GetCategoryIcon(entry.id,state.icon))
              local label=Label(card,entry.name,10,1,1,1);label:SetPoint('TOP',icon,'BOTTOM',0,-3)
              label:SetSize(100,24);label:SetWordWrap(false)
              card:SetScript('OnEnter',function(self)
                if GameTooltip then GameTooltip:SetOwner(self,'ANCHOR_RIGHT');GameTooltip:SetText(entry.name);GameTooltip:Show() end
              end)
              card:SetScript('OnLeave',function() if GameTooltip then GameTooltip:Hide() end end)
              card:SetMovable(true);card:EnableMouse(true);card:RegisterForDrag('LeftButton')
              local dragProfile,slot
              card:SetScript('OnDragStart',function(self)
                dragProfile=ns.ProfileManager and ns.ProfileManager:GetActiveProfileName()
                if dragProfile=='Default' then dragProfile=nil;info:SetText('Default is read-only. Duplicate it to change Utility Bar settings.');return end
                slot=nil;self:StartMoving()
                self:SetScript('OnUpdate',function(_,elapsed)
                  local x=GetCursorPosition()
                  local scale=scroll:GetEffectiveScale()
                  local left=scroll:GetLeft()
                  if not x or not left or not scale or scale<=0 then return end
                  x=x/scale-left
                  local offset=scroll:GetHorizontalScroll()
                  if x<20 then offset=math.max(0,offset-300*elapsed)
                  elseif x>470 then offset=math.min(maxOffset,offset+300*elapsed) end
                  scroll:SetHorizontalScroll(offset)
                  slot=math.max(1,math.min(#categories+1,math.floor((x+offset-52)/110)+2))
                  markerFrame:ClearAllPoints()
                  markerFrame:SetPoint('TOPLEFT',holder,'TOPLEFT',math.max(0,(slot-1)*110-3),0)
                  markerFrame:Show()
                end)
              end)
              card:SetScript('OnDragStop',function(self)
                if not dragProfile then return end
                local startedProfile=dragProfile
                dragProfile=nil
                self:StopMovingOrSizing();self:SetScript('OnUpdate',nil);markerFrame:Hide()
                if not ns.ProfileManager or ns.ProfileManager:GetActiveProfileName()~=startedProfile then
                  info:SetText('Active profile changed; Utility Bar settings were not changed.')
                  Render('Utility Bar','Layout');return
                end
                if slot then
                  local before=categories[slot] and categories[slot].id or nil
                  changeUtility(function() return utility:MoveCategoryBefore(entry.id,before) end,'Layout')
                else Render('Utility Bar','Layout') end
              end)
              card:SetScript('OnHide',function(self)
                if dragProfile then self:StopMovingOrSizing();self:SetScript('OnUpdate',nil);dragProfile=nil;markerFrame:Hide() end
              end)
            end
          elseif subpage=='Buttons' then
            AddNumber('Button size',config.buttonSize or 30,20,64,1,248,-175,260,function(value)
              changeUtility(function() return utility:SetDisplayOption('buttonSize',value) end,subpage)
            end)
            AddNumber('Spacing',config.spacing or 6,0,20,1,248,-225,260,function(value)
              changeUtility(function() return utility:SetDisplayOption('spacing',value) end,subpage)
            end)
            AddButton('Category visibility',248,-275,220,function() Render('Utility Bar','Categories') end)
          elseif subpage=='Appearance' then
            info:SetText('Category icons use game item and spell textures. Button size and spacing are under Buttons; additional theming is deferred.')
          else
            local entries=utility:GetEntries(true)
            if utilitySelectedKey then
              for index,entry in ipairs(entries) do
                if entry.kind..':'..entry.id==utilitySelectedKey then utilityIndex=index;break end
              end
            end
            utilityIndex=math.max(1,math.min(utilityIndex,#entries))
            local selected=entries[utilityIndex]
            utilitySelectedKey=selected and selected.kind..':'..selected.id or nil
            local summary=selected and
              ('%d/%d: %s | %s%s%s'):format(utilityIndex,#entries,utility:GetEntryName(selected),
                selected.placement,selected.favorite and ' | favorite' or '',selected.excluded and ' | excluded' or '')
              or 'No entries discovered or added.'
            info:SetText(summary)
            local choices={}
            for _,entry in ipairs(entries) do
              choices[#choices+1]={entry.kind..':'..entry.id,
                ('|T%s:16:16:0:0|t %s'):format(tostring(utility:GetCategoryIcon('custom',entry)),utility:GetEntryName(entry))}
            end
            if not selected then choices={{'none','No entries'}} end
            local entrySelect=AddDropdown('Entry',utilitySelectedKey or 'none',choices,248,-175,300,function(value)
              utilitySelectedKey=value;Render('Utility Bar','Entries')
            end)
            if not selected then entrySelect:SetDisabledState(true) end
            AddDropdown('Type',utilityKind,{{'item','Item'},{'toy','Toy'},{'mount','Mount'},{'spell','Spell'}},570,-175,220,function(value)
              utilityKind=value;Render('Utility Bar','Entries')
            end)
            local input=CreateFrame('EditBox',nil,content,'InputBoxTemplate')
            input:SetSize(125,24);input:SetPoint('TOPLEFT',content,'TOPLEFT',260,-225)
            input:SetAutoFocus(false);input:SetNumeric(true);RegisterWidget(input)
            AddButton('Add typed ID',410,-225,160,function()
              local id=tonumber(input:GetText())
              changeUtility(function() return utility:Add(utilityKind,id) end,'Entries')
            end)
            local assignChoices={}
            local assignmentFound=false
            for _,candidate in ipairs(utility:GetCategories()) do
              assignChoices[#assignChoices+1]={candidate.id,candidate.name}
              if candidate.id==utilityAssignmentCategory then assignmentFound=true end
            end
            if not assignmentFound then utilityAssignmentCategory=assignChoices[1][1] end
            AddDropdown('Assign to',utilityAssignmentCategory,assignChoices,585,-225,300,function(value)
              utilityAssignmentCategory=value;Render('Utility Bar','Entries')
            end)
            local function selectedChange(action)
              if not selected then info:SetText('Select an entry first.');return end
              changeUtility(action,'Entries')
            end
            AddButton('Remove manual',248,-275,160,function()
              selectedChange(function() return utility:Remove(selected.kind,selected.id) end)
            end)
            local favorite=AddToggle('Favorite',selected and selected.favorite==true,418,-275,200,function()
              selectedChange(function() return utility:Favorite(selected.kind,selected.id,not selected.favorite) end)
            end)
            local excluded=AddToggle('Exclude entry',selected and selected.excluded==true,650,-275,220,function()
              selectedChange(function() return utility:Exclude(selected.kind,selected.id,not selected.excluded) end)
            end)
            if not selected then favorite:SetDisabledState(true);excluded:SetDisabledState(true) end
            AddButton('Move earlier',248,-325,160,function()
              selectedChange(function()
                local ok,message=utility:Move(selected.kind,selected.id,-1)
                if ok then utilityIndex=utilityIndex-1 end
                return ok,message
              end)
            end)
            AddButton('Move later',418,-325,160,function()
              selectedChange(function()
                local ok,message=utility:Move(selected.kind,selected.id,1)
                if ok then utilityIndex=utilityIndex+1 end
                return ok,message
              end)
            end)
            AddButton('Assign to category',588,-325,200,function()
              selectedChange(function() return utility:SetCategoryEntry(utilityAssignmentCategory,selected.kind,selected.id,true) end)
            end)
            AddButton('Clear exclusions',248,-375,220,function()
              changeUtility(function() return utility:ClearExclusions() end,'Entries')
            end)
          end
        end
          elseif category == 'Cast Bars' then
        frame.accentPreview:Hide();accentText:Hide();previewTitle:SetText('')
        local cb=ns.CastBars
        if not cb or not cb.GetSettings then
          info:SetText('Cast Bars are not loaded.')
        else
          local unit=(subpage or 'Player'):lower()
          if unit=='target' or unit=='focus' then
            info:SetText('Target and focus use Blizzard cast bars. Armory appearance customization is unavailable.')
          else
          local s=cb:GetSettings(unit)
          cb:BeginAppearancePreview()
          info:SetText('Drag sliders for live preview. Apply saves; Close discards pending changes.')
          if cb.EnsureSettingsPreview then
            castPreview=cb:EnsureSettingsPreview(content)
            castPreview:ClearAllPoints()
            castPreview:SetPoint('TOPLEFT',content,'TOPLEFT',370,-162)
            castPreview:Show()
            cb:UpdateSettingsPreview(unit)
          end
          local function change(key,value)
            local pm=ns.ProfileManager
            if pm and pm:GetActiveProfileName()=='Default' then
              if pm.PromptProtectedDefault then pm:PromptProtectedDefault() end
              return
            end
            if cb:SetOption(unit,key,value) then
              if cb.UpdateSettingsPreview then cb:UpdateSettingsPreview(unit) end
              if applyFooter then applyFooter:SetDisabledState(false) end
            end
          end
          local function sliderRow(label,key,min,max,step,y)
            local row=RegisterWidget(CreateCard(frame,248,y,688,62))
            local title=Label(row,label,12,.93,.88,.77)
            title:SetPoint('TOPLEFT',12,-8)
            local value=Label(row,'',12,.96,.79,.45)
            value:SetPoint('TOPRIGHT',-12,-8)
            local slider=CreateFrame('Slider',nil,row,'OptionsSliderTemplate')
            slider:SetPoint('TOPLEFT',18,-34);slider:SetSize(590,16)
            slider:SetMinMaxValues(min,max);slider:SetValueStep(step)
            if slider.SetObeyStepOnDrag then slider:SetObeyStepOnDrag(true) end
            slider:SetValue(s[key])
            local function fmt(v)
              return key=='scale' and ('%d%%'):format(math.floor(v*100+.5))
                or ('%d px'):format(math.floor(v+.5))
            end
            value:SetText(fmt(s[key]))
            slider:SetScript('OnValueChanged',function(_,v)
              v=math.floor(v/step+.5)*step
              change(key,v);value:SetText(fmt(v))
            end)
          end
          sliderRow('Width','width',100,500,5,-257)
          sliderRow('Height','height',8,50,1,-327)
          sliderRow('Scale','scale',.5,1.5,.05,-397)
          AddChoice('Texture',s.texture,{{'smooth','Smooth'},{'flat','Flat'},{'gradient','Gradient'}},248,-478,190,function(value)
            change('texture',value);Render('Cast Bars',subpage)
          end)
          AddChoice('Color',s.colorMode,{{'theme','Theme'},{'class','Class'},{'custom','Custom'}},448,-478,190,function(value)
            change('colorMode',value);Render('Cast Bars',subpage)
          end)
          AddToggle('Enabled',s.enabled==true,648,-478,190,function()
            change('enabled',not s.enabled);Render('Cast Bars',subpage)
          end)
          AddButton('Reset '..unit,248,-534,190,function()
            local pm=ns.ProfileManager
            if pm and pm:GetActiveProfileName()=='Default' then
              if pm.PromptProtectedDefault then pm:PromptProtectedDefault() end
              return
            end
            cb:ResetAppearanceUnit(unit);Render('Cast Bars',subpage)
          end)
          local shape=RegisterWidget(Label(frame,
            'Shape: Rectangle (rounded corners require a dedicated mask asset)',11,.8,.75,.68))
          shape:SetPoint('TOPLEFT',450,-542)
          end
        end
elseif category == 'Whispers' then
      -- ============================================================
      -- WHISPERS MODULE (STAGE 1: TABBED & SEPARATE POPUP WINDOWS)
      -- ============================================================
      frame.accentPreview:Hide()
      accentText:Hide()
      previewTitle:SetText('')

      local wm = ns.WhisperManager
      if not wm then
        info:SetText('Whisper Manager module is not loaded. Check ArmoryPrototype.toc.')
      else
        local s = wm:GetSettings()
        if subpage == 'History & Actions' then
          info:SetText('Test whisper windows, manage saved history, or open the whisper frame (/armorywhispers).')

          AddButton('Send Test Whisper', 248, -180, 260, function()
            wm:SimulateTestWhisper()
            Render('Whispers', 'History & Actions')
          end, true)

          AddButton('Toggle Whisper Window (/armorywhispers)', 248, -225, 290, function()
            if ns.WhisperWindow then
              ns.WhisperWindow:Toggle()
            end
          end)

          AddButton('Clear All Saved Whisper History', 248, -280, 260, function()
            wm:ClearHistory(nil)
            info:SetText('|cff1eff00All saved whisper history cleared.|r')
          end)

          local histNote = RegisterWidget(Label(frame,
            'History is bounded to 100 messages per contact in SavedVariables.',
            11, 0.80, 0.76, 0.69))
          histNote:SetPoint('TOPLEFT', 248, -335)
        else
          info:SetText('Configure Modern Armory whisper pop-up windows and layout mode. Changes save immediately.')

          local enabled = s.enabled ~= false
          local enBtn = AddToggle('Whisper Windows',enabled,248,-180,280,function()
            s.enabled = not enabled
            Render('Whispers', 'General')
          end)
          enBtn:SetSelected(enabled)

          AddChoice('Window Layout',s.displayMode,{{'separate','Separate Popups'},{'tabbed','Tabbed Window'}},248,-225,420,function(value)
            s.displayMode = value
            if ns.WhisperWindow and #wm:GetConversations() > 0 then
              ns.WhisperWindow:RefreshAll()
            end
            Render('Whispers', 'General')
          end)

          -- INCOMING WHISPER AUTO-OPEN
          local incoming = s.autoOpenIncoming ~= false
          local incomingBtn = AddToggle(
            'Auto-Open Incoming',incoming,
            248, -270, 280,
            function()
              s.autoOpenIncoming = not incoming
              Render('Whispers', 'General')
            end
          )
          incomingBtn:SetSelected(incoming)

          -- OUTGOING WHISPER AUTO-OPEN
          local outgoing = s.autoOpenOutgoing ~= false
          local outgoingBtn = AddToggle(
            'Auto-Open Outgoing',outgoing,
            248, -315, 280,
            function()
              s.autoOpenOutgoing = not outgoing
              Render('Whispers', 'General')
            end
          )
          outgoingBtn:SetSelected(outgoing)

          local playSound = s.playSound ~= false
          local sndBtn = AddToggle('Play Whisper Sound',playSound,248,-360,280,function()
            s.playSound = not playSound
            Render('Whispers', 'General')
          end)
          sndBtn:SetSelected(playSound)

          local hideChat = s.hideFromChat == true
          local hcBtn = AddToggle('Hide Whispers from Main Chat',hideChat,248,-405,280,function()
            s.hideFromChat = not hideChat
            Render('Whispers', 'General')
          end)
          hcBtn:SetSelected(hideChat)

          AddButton('Send Test Whisper', 248, -465, 220, function()
            wm:SimulateTestWhisper()
          end)

          local scale = ns.ScaleManager and ns.ScaleManager:GetModuleScale('Whispers') or 1
          AddButton(('Whisper Scale: %d%% (Open Scaling)'):format(math.floor(scale * 100 + 0.5)), 480, -465, 260, function()
            Render('General', 'Scaling')
          end)

          local note = RegisterWidget(Label(frame,
            'Supports character and Battle.net whispers in both Tabbed and Separate Popup modes.',
            11, 0.80, 0.76, 0.69))
          note:SetPoint('TOPLEFT', 248, -520)
        end
      end

    elseif category == 'Character Sheet' and subpage == 'Statistics' then
      previewTitle:SetText('STAT DISPLAY')
      frame.accentPreview:Hide()
      accentText:Hide()
      ArmoryPrototypeDB = ArmoryPrototypeDB or {}
      ArmoryPrototypeDB.statBars = ArmoryPrototypeDB.statBars or {}
      local cfg = ArmoryPrototypeDB.statBars
      info:SetText('Configure secondary stat bars. Changes save immediately.')
      local function Toggle(key, label, default, y)
        local enabled = cfg[key]
        if enabled == nil then enabled = default end
        AddToggle(label,enabled,248,y,285,function()
          cfg[key] = not enabled
          if ns.panel and ns.panel:IsShown() then ns.Refresh() end
          Render('Character Sheet', 'Statistics')
        end)
      end
      AddChoice('Display',cfg.style or 'bars',{{'numbers','Numbers Only'},{'bars','Bars'}},248,-200,285,function(value)
        cfg.style = value
        if ns.panel and ns.panel:IsShown() then ns.Refresh() end
        Render('Character Sheet', 'Statistics')
      end)
      local modes = {class='Class Color',theme='Theme Color',proximity='DR Proximity',custom='Custom Color'}
      AddMenu('Bar Color: ' .. (modes[cfg.colorMode or 'class']), 248, -243, 285, function(owner)
        if MenuUtil and MenuUtil.CreateContextMenu then
          MenuUtil.CreateContextMenu(owner, function(_, root)
            for _, id in ipairs({'class','theme','proximity','custom'}) do
              root:CreateButton(modes[id], function()
                cfg.colorMode = id
                if ns.panel and ns.panel:IsShown() then ns.Refresh() end
                Render('Character Sheet', 'Statistics')
              end)
            end
          end)
        else
          local ids = {'class','theme','proximity','custom'}
          for i, id in ipairs(ids) do
            if id == (cfg.colorMode or 'class') then cfg.colorMode = ids[i % #ids + 1] break end
          end
          if ns.panel and ns.panel:IsShown() then ns.Refresh() end
          Render('Character Sheet', 'Statistics')
        end
      end)
      AddButton('Choose Bar Color', 248, -286, 285, function()
        if not ColorPickerFrame or not ColorPickerFrame.SetupColorPickerAndShow then return end
        local c = cfg.customColor or {.4,.7,1}
        ColorPickerFrame:SetupColorPickerAndShow({r=c[1],g=c[2],b=c[3],hasOpacity=false,
          swatchFunc=function()
            local r,g,b = ColorPickerFrame:GetColorRGB()
            cfg.customColor = {r,g,b}; cfg.colorMode = 'custom'
            if ns.panel and ns.panel:IsShown() then ns.Refresh() end
          end,
          cancelFunc=function() cfg.customColor = {c[1],c[2],c[3]}
            if ns.panel and ns.panel:IsShown() then ns.Refresh() end end})
      end)
      Toggle('showRating','Show Rating Values',true,-329)
      Toggle('showMarkers','Show DR Markers',true,-372)
      Toggle('tooltips','Detailed Tooltips',true,-415)
      AddButton('Reset Stat Bar Settings', 248, -475, 285, function()
        ArmoryPrototypeDB.statBars = nil
        if ns.panel and ns.panel:IsShown() then ns.Refresh() end
        Render('Character Sheet', 'Statistics')
      end)
      local note = RegisterWidget(Label(frame,'DR proximity is estimated from Blizzard rating bonus; not a verified raw rating conversion.',11,.8,.75,.65))
      note:SetPoint('TOPLEFT', 248, -530)

    elseif category == 'Stat Priority' then
      pageTitle:SetText('Stat Priority')
      RenderStatPriority(subpage, Render)

    elseif category == 'Appearance' then
      local manager = ns.ThemeManager
      if not manager then
        info:SetText('Theme Manager not loaded. Check ArmoryPrototype.toc.')
      else
        local p = manager:GetPending()
        local choices = manager:GetThemeOptions(p.theme)
        info:SetText('Preview your appearance. Only Apply changes the active theme.')
        previewTitle:SetText('BASE THEME')
        frame.accentPreview:Hide()
        accentText:Hide()
        local themeName = 'Modern Armory'
        for _, choice in ipairs(choices) do
          if p.theme == choice.id then
            themeName = choice.name
            if not choice.available then
              themeName = themeName .. ' (unavailable)'
            end
            break
          end
        end
        AddMenu('Theme: ' .. themeName,248,-215,220,function(owner)
          if MenuUtil and MenuUtil.CreateContextMenu then
            MenuUtil.CreateContextMenu(owner, function(_, root)
              root:CreateTitle('Select Theme')
              for _, choice in ipairs(choices) do
                local label, id = choice.name, choice.id
                if not choice.available then
                  label = label .. ' (unavailable)'
                end
                root:CreateButton(label, function()
                  p.theme = id
                  Render('Appearance', 'Themes')
                end)
              end
            end)
          else
            for i, choice in ipairs(choices) do
              if choice.id == p.theme then
                p.theme = choices[(i % #choices) + 1].id
                Render('Appearance', 'Themes')
                return
              end
            end
            p.theme = 'modernarmory'
            Render('Appearance', 'Themes')
          end
        end)
        local accentNames = {gold='Classic Gold', faction='Faction Color',
          class='Character Class Color', custom='Custom Color'}
        AddMenu('Accent: ' .. (accentNames[p.accentMode] or 'Character Class Color'),
          248, -265, 220, function(owner)
          local accents = {{'Classic Gold','gold'}, {'Faction Color','faction'},
            {'Character Class Color','class'}, {'Custom Color','custom'}}
          if MenuUtil and MenuUtil.CreateContextMenu then
            MenuUtil.CreateContextMenu(owner, function(_, root)
              root:CreateTitle('Accent Color')
              for _, choice in ipairs(accents) do
                local label, id = choice[1], choice[2]
                root:CreateButton(label, function()
                  p.accentMode = id
                  Render('Appearance', 'Themes')
                end)
              end
            end)
          else
            local order = {'gold','faction','class','custom'}
            for i, id in ipairs(order) do
              if id == p.accentMode then
                p.accentMode = order[(i % #order) + 1]
                break
              end
            end
            Render('Appearance', 'Themes')
          end
        end)
        AddButton('Choose Custom Color', 248, -315, 220, function()
          OpenCustomColorPicker(function() Render('Appearance', 'Themes') end)
        end)
        AddToggle('Faction Emblem',p.factionEmblem==true,248,-365,220,function()
          p.factionEmblem = not p.factionEmblem
          Render('Appearance', 'Themes')
        end)
        local cr, cg, cb = 0.86, 0.67, 0.32
        if p.accentMode == 'custom' then
          cr, cg, cb = unpack(p.customColor)
        elseif p.accentMode == 'faction' then
          if UnitFactionGroup('player') == 'Alliance' then
            cr, cg, cb = 0.24, 0.49, 0.90
          elseif UnitFactionGroup('player') == 'Horde' then
            cr, cg, cb = 0.82, 0.19, 0.19
          end
        elseif p.accentMode == 'class' then
          local _, class = UnitClass('player')
          local color = class and RAID_CLASS_COLORS and RAID_CLASS_COLORS[class]
          if color then cr, cg, cb = color.r, color.g, color.b end
        end
        frame.accentPreview:SetColorTexture(cr, cg, cb, 1)
        frame.accentPreview:ClearAllPoints()
        frame.accentPreview:SetPoint('TOPLEFT', content, 'TOPLEFT', 248, -420)
        frame.accentPreview:Show()
        accentText:SetText('Pending accent preview')
        accentText:Show()
        local resolved = manager:ResolveThemeID(p.theme)
        local previewTexture = manager:GetTextureFor('Minimap', p.theme)
        if previewTexture then
          livePreview:SetTexture(previewTexture)
          livePreview:Show()
          livePreviewLabel:Show()
          livePreviewCaption:SetText('Minimap artwork: ' .. (manager.themes[resolved] and manager.themes[resolved].name or resolved)
            .. ' | Accent: ' .. p.accentMode)
        else
          livePreview:SetTexture(nil)
          livePreview:Hide()
          livePreviewLabel:Hide()
          if resolved == 'darkobsidian' then
            livePreviewCaption:SetText('Dark Obsidian uses core colors; optional artwork is not required.')
          elseif manager.themes[resolved] and not manager:IsThemeAvailable(resolved) then
            livePreviewCaption:SetText('Optional artwork unavailable; Modern Armory colors are active until the pack loads.')
          else
            livePreviewCaption:SetText('No matching optional theme artwork is available.')
          end
        end
        livePreviewCaption:Show()
        pendingNotice:SetText(manager:HasPendingChanges() and 'Unsaved appearance changes' or 'No pending appearance changes')
        pendingNotice:Show()
      end

    elseif category == 'General' and subpage == 'Scaling' then
      frame.accentPreview:Hide()
      accentText:Hide()
      previewTitle:SetText('')
      local sm = ns.ScaleManager
      if not sm then
        info:SetText('Scale Manager is not loaded. Check ArmoryPrototype.toc.')
      else
        local pending = sm:GetPending()
        info:SetText('Adjust scales, then Apply. Live frames resize when registered.')
        local moduleIDs = sm:GetModuleIDs()
        local totalPages = math.max(1, math.ceil(#moduleIDs / 5))
        frame.scalePage = math.max(1, math.min(frame.scalePage or 1, totalPages))
        local function changePage(value)
          frame.scalePage = value
          Render('General', 'Scaling')
        end

        local moduleRows = {}
        local function ScaleRow(label, y, moduleID)
          local current = moduleID and pending.modules[moduleID] or pending.global
          local row = RegisterWidget(CreateCard(frame, 248, y, 688, 60))
          local title = Label(row, label, 12, 0.93, 0.88, 0.77)
          title:SetPoint('TOPLEFT', 12, -8)
          local number = Label(row, ('%d%%'):format(math.floor(current * 100 + 0.5)),
            12, 0.96, 0.79, 0.45)
          number:SetPoint('TOPRIGHT', -15, -8)
          local slider = CreateFrame('Slider', nil, row, 'OptionsSliderTemplate')
          slider:SetPoint('TOPLEFT', 20, -33)
          slider:SetSize(560, 16)
          slider:SetMinMaxValues(50, 150)
          slider:SetValueStep(1)
          if slider.SetObeyStepOnDrag then slider:SetObeyStepOnDrag(true) end
          slider:SetValue(math.floor(current * 100 + 0.5))
          local lower = slider.Low or _G[slider:GetName() and (slider:GetName() .. 'Low') or '']
          local upper = slider.High or _G[slider:GetName() and (slider:GetName() .. 'High') or '']
          if lower then lower:SetText('50%') end
          if upper then upper:SetText('150%') end
          if moduleID then
            moduleRows[moduleID] = { slider = slider, number = number }
          end
          slider:SetScript('OnValueChanged', function(self, value)
            if self._syncing then return end
            local scale = math.floor(value + 0.5) / 100
            if moduleID then
              sm:SetPreviewModule(moduleID, scale)
            else
              sm:SetPreviewGlobal(scale)
              for id, entry in pairs(moduleRows) do
                local mVal = pending.modules[id] or scale
                entry.slider._syncing = true
                entry.slider:SetValue(math.floor(mVal * 100 + 0.5))
                entry.slider._syncing = nil
                entry.number:SetText(('%d%%'):format(math.floor(mVal * 100 + 0.5)))
              end
            end
            number:SetText(('%d%%'):format(math.floor(scale * 100 + 0.5)))
            if frame.scaleNotice then
              frame.scaleNotice:SetText(sm:HasPendingChanges()
                and 'Unsaved scale changes' or 'No pending scale changes')
            end
            if applyFooter then applyFooter:SetDisabledState(not sm:HasPendingChanges()) end
          end)
          return row
        end

        ScaleRow('Global UI Scale', -165, nil)
        local start = (frame.scalePage - 1) * 5 + 1
        for i = start, math.min(start + 4, #moduleIDs) do
          local moduleID = moduleIDs[i]
          ScaleRow(moduleID, -240 - (i - start) * 66, moduleID)
        end
        local prev = AddButton('Previous', 248, -577, 120, function()
          changePage(math.max(1, frame.scalePage - 1))
        end)
        prev:SetDisabledState(frame.scalePage == 1)
        local nextBtn = AddButton('Next', 382, -577, 120, function()
          changePage(math.min(totalPages, frame.scalePage + 1))
        end)
        nextBtn:SetDisabledState(frame.scalePage == totalPages)
        local pageLabel = RegisterWidget(Label(frame,
          ('Page %d of %d'):format(frame.scalePage, totalPages), 11, 0.80, 0.77, 0.69))
        pageLabel:SetPoint('TOPLEFT', 520, -585)
        frame.scaleNotice = RegisterWidget(Label(frame,
          sm:HasPendingChanges() and 'Unsaved scale changes' or 'No pending scale changes',
          11, 0.96, 0.74, 0.47))
        frame.scaleNotice:SetPoint('TOPLEFT', 690, -585)
        ns.Pagination.Attach(contentScroll, {
          getPage=function() return frame.scalePage end,
          getCount=function() return totalPages end,
          onChange=changePage,
        })
      end

    elseif category == 'General' and subpage == 'Profiles' then
      frame.accentPreview:Hide()
      accentText:Hide()
      previewTitle:SetText('')
      local pm = ns.ProfileManager
      if not pm then
        info:SetText('Profile Manager is not loaded. Check ArmoryPrototype.toc.')
      else
        pm:Initialize()
        local character = pm:GetCharacterData()
        local selected = frame.profileSelection or character.profile or 'Default'
        if not pm:GetProfile(selected) then selected = 'Default' end
        frame.profileSelection = selected
        info:SetText('Choose a profile, apply its layout and module preferences, or save current settings.')

        local function SortedNames()
          local names = {}
          for name in pairs(pm:GetProfiles()) do
            if name ~= 'Default' then names[#names + 1] = name end
          end
          table.sort(names)
          table.insert(names, 1, 'Default')
          return names
        end

        local function ProfileMenu(owner, onChoose, includeInherit, includeNew)
          local names = SortedNames()
          if MenuUtil and MenuUtil.CreateContextMenu then
            MenuUtil.CreateContextMenu(owner, function(_, root)
              root:CreateTitle('Choose Profile')
              if includeInherit then
                root:CreateButton('Use Character Profile', function() onChoose(nil) end)
              end
              for _, name in ipairs(names) do
                local choice = name
                root:CreateButton(choice .. (choice == 'Default' and ' (Read Only)' or ''),
                  function() onChoose(choice) end)
              end
              if includeNew then
                root:CreateDivider()
                root:CreateButton('+ New Profile...', function()
                  frame.profileCreateAssign = onChoose
                  frame:ShowProfileNamePrompt('Create', 'Default')
                end)
              end
            end)
          else
            local nextName = names[1]
            for i, name in ipairs(names) do
              if name == selected then nextName = names[(i % #names) + 1] break end
            end
            onChoose(nextName)
          end
        end

        local profileCard = RegisterWidget(CreateCard(frame, 248, -165, 688, 132))
        local libraryLabel = Label(profileCard, 'ACCOUNT-WIDE PROFILES', 12, 0.92, 0.77, 0.47)
        libraryLabel:SetPoint('TOPLEFT', 14, -12)
        local profileBtn = StyledButton(profileCard, 'Selected: ' .. selected .. '  v', 300, 28, false,
          function(owner)
            ProfileMenu(owner, function(name)
              frame.profileSelection = name or 'Default'
              Render('General', 'Profiles')
            end, false, false)
          end)
        profileBtn:SetPoint('TOPLEFT', 14, -40)
        local activeLabel = Label(profileCard,
          'Active: ' .. tostring(pm:GetActiveProfileName()), 11, 0.79, 0.77, 0.72)
        activeLabel:SetPoint('TOPLEFT', 330, -45)
        local assign = StyledButton(profileCard, 'Assign to Character', 174, 26, false, function()
          local ok, message = pm:SelectAndApplyCharacterProfile(frame.profileSelection)
          if not ok then
            info:SetText(message or 'Could not assign profile.')
            return
          end
          if ns.BankWindow and ns.BankWindow.ApplyLayoutSettings then
            ns.BankWindow:ApplyLayoutSettings()
          end
          Render('General', 'Profiles')
          if message then info:SetText(message) end
        end)
        assign:SetPoint('TOPLEFT', 14, -84)

        local applyProfile = StyledButton(profileCard, 'Apply Selected', 166, 26, true, function()
          local ok, message = pm:SelectAndApplyProfile(frame.profileSelection)
          if not ok then
            info:SetText(message or 'Could not apply profile.')
            return
          end
          if ns.BankWindow and ns.BankWindow.ApplyLayoutSettings then
            ns.BankWindow:ApplyLayoutSettings()
          end
          Render('General', 'Profiles')
          info:SetText('Applied profile: ' .. frame.profileSelection ..
            (ns.ModuleManager and ns.ModuleManager:NeedsReload() and ' (some module changes require a reload)' or ''))
        end)
        applyProfile:SetPoint('TOPLEFT', 197, -84)

        local saveProfile = StyledButton(profileCard, 'Save Current', 150, 26, false, function()
          local name = frame.profileSelection
          if name == 'Default' then
            info:SetText('Default is read-only. Use Copy Selected to customize.')
            return
          end
          if pm:IsSharedProfile(name) then
            frame:ShowSharedProfilePrompt(name)
            return
          end
          local ok, message = pm:SaveCurrentToProfile(name, false)
          info:SetText(ok and ('Saved current layout to ' .. name)
            or (message or 'Unable to save profile.'))
        end)
        saveProfile:SetPoint('TOPLEFT', 376, -84)
        saveProfile:SetDisabledState(selected == 'Default')

        local protectedLabel = Label(profileCard,
          selected == 'Default' and 'Default is a protected, read-only layout baseline.'
            or (pm:IsSharedProfile(selected) and 'Shared profile: editing affects multiple assignments.'
            or 'User-created profile.'), 11, 0.90, 0.72, 0.51)
        protectedLabel:SetPoint('TOPLEFT', 14, -116)

        if not frame.profileNameDialog then
          local dialog = CreateFrame('Frame', nil, frame)
          dialog:SetSize(420, 180)
          dialog:SetPoint('CENTER', frame, 'CENTER')
          dialog:SetFrameStrata('FULLSCREEN_DIALOG')
          dialog:SetFrameLevel(frame:GetFrameLevel() + 30)
          dialog:EnableMouse(true)
          local bg = dialog:CreateTexture(nil, 'BACKGROUND')
          bg:SetAllPoints()
          bg:SetColorTexture(0.07, 0.08, 0.10, 0.99)
          ns.ApplyBorder(dialog, 0.86, 0.67, 0.32, 1)
          local title = Label(dialog, 'Profile Name', 16)
          title:SetPoint('TOPLEFT', 18, -16)
          local input = CreateFrame('EditBox', nil, dialog, 'InputBoxTemplate')
          input:SetSize(350, 28)
          input:SetPoint('TOPLEFT', 25, -58)
          input:SetAutoFocus(false)
          input:SetMaxLetters(64)
          local feedback = Label(dialog, '', 11, 1, 0.50, 0.43)
          feedback:SetPoint('TOPLEFT', 22, -94)
          local cancel = StyledButton(dialog, 'Cancel', 100, 28, false, function()
            dialog:Hide()
            frame.profileCreateAssign = nil
          end)
          cancel:SetPoint('BOTTOMRIGHT', -18, 15)
          local confirm = StyledButton(dialog, 'Save', 100, 28, true, function()
            local action = dialog.action
            local old = dialog.source
            local new = input:GetText()
            local ok, message
            if action == 'Rename' then
              ok, message = pm:RenameProfile(old, new)
            elseif action == 'Duplicate' then
              ok, message = pm:DuplicateProfile(old, new)
            else
              ok, message = pm:CreateProfile(new, old)
            end
            if not ok then feedback:SetText(message or 'Unable to save.') return end
            dialog:Hide()
            frame.profileSelection = new:match('^%s*(.-)%s*$')
            if frame.profileCreateAssign then
              frame.profileCreateAssign(frame.profileSelection)
              frame.profileCreateAssign = nil
            end
            Render('General', 'Profiles')
          end)
          confirm:SetPoint('RIGHT', cancel, 'LEFT', -8, 0)
          input:SetScript('OnEnterPressed', function() confirm:Click() end)
          input:SetScript('OnEscapePressed', function() cancel:Click() end)
          frame.profileNameDialog = dialog
          frame.ShowProfileNamePrompt = function(_, action, source)
            dialog.action = action
            dialog.source = source
            title:SetText(action .. ' Profile')
            input:SetText(action == 'Rename' and source or '')
            feedback:SetText('')
            dialog:Show()
            input:SetFocus()
            input:HighlightText()
          end
          dialog:Hide()
        end

AddButton('New Profile' , 248, -310, 145, function()
frame.profileCreateAssign = nil
frame:ShowProfileNamePrompt('Create', 'Default')
end)
AddButton('Duplicate Profile', 402, -310, 145, function()
frame.profileCreateAssign = nil
frame:ShowProfileNamePrompt('Duplicate', selected)
end)
local rename = AddButton('Rename', 556, -310, 130, function()
frame:ShowProfileNamePrompt('Rename', selected)
end)
rename:SetDisabledState(selected == 'Default')
local delete = AddButton('Delete', 695, -310, 130, function()
local ok, message = pm:DeleteProfile(selected, false)
if ok then frame.profileSelection = 'Default'; Render('General', 'Profiles')
else info:SetText(message or 'Delete failed.') end
end)
delete:SetDisabledState(selected == 'Default')
local resetProfile = AddButton('Reset Profile', 834, -310, 102, function()
  StaticPopup_Show('ARMORY_RESET_PROFILE_CONFIRM', selected, nil, selected)
end)
resetProfile:SetDisabledState(selected == 'Default')
local enabled = character.specProfilesEnabled == true
local specToggle = AddToggle('Enable Specialization Profiles',enabled,
248, -365, 290, function()
pm:SetSpecProfilesEnabled(not enabled)
Render('General', 'Profiles')
end)
specToggle:SetSelected(enabled)
local count = GetNumSpecializations and GetNumSpecializations() or 0
for i = 1, math.min(count or 0, 4) do
local specID, specName = GetSpecializationInfo(i)
if specID then
local assigned = character.specProfiles[specID]
local display = assigned or 'Use Character Profile'
local y = -405 - (i - 1) * 41
local label = RegisterWidget(Label(frame, specName, 12, 0.93, 0.90, 0.83))
label:SetPoint('TOPLEFT', 255, y - 6)
local choose = AddMenu(display,505,y,300,function(owner)
ProfileMenu(owner, function(name)
pm:AssignSpecProfile(specID, name)
Render('General', 'Profiles')
end, true, true)
end)
choose:SetDisabledState(not enabled)
end
end
local note = RegisterWidget(Label(frame,
  'Automatic specialization switching applies your assigned profile on login and spec change.',
  11, 0.77, 0.73, 0.65))
note:SetPoint('TOPLEFT', 248, -580)
end
elseif category == 'Minimap' then
frame.accentPreview:Hide()
accentText:Hide()
previewTitle:SetText('')
local mm = ns.MinimapModule
if not mm then
info:SetText('Minimap module is not loaded. Check ArmoryPrototype.toc.')
else
local settings = mm:GetSettings()
if subpage == 'Button Drawer' then
info:SetText('Configure the optional addon-button drawer. Compatible buttons are collected when enabled.')
local enabled = settings.drawerEnabled ~= false
AddToggle('Button Drawer',enabled,248,-190,280,function()
mm:SetDrawerEnabled(not enabled)
if ns.ButtonDrawer then ns.ButtonDrawer:Refresh() end
Render('Minimap', 'Button Drawer')
end)
local collect = settings.drawerAutoCollect ~= false
AddToggle('Auto Collect',collect,248,-235,280,function()
settings.drawerAutoCollect = not collect
if ns.ButtonDrawer then ns.ButtonDrawer:Refresh() end
Render('Minimap', 'Button Drawer')
end)
AddButton('Refresh Compatible Buttons', 248, -290, 280, function()
if ns.ButtonDrawer then ns.ButtonDrawer:Refresh() end
Render('Minimap', 'Button Drawer')
end)
local note = RegisterWidget(Label(frame,
'Only compatible unprotected buttons are collected. Disabling restores original positions.',
11, .80, .76, .69))
note:SetPoint('TOPLEFT', 248, -342)
else
info:SetText('Minimap positioning and preferences. Blizzard map functionality is preserved.')
local locked = mm:IsLocked()
AddToggle('Lock Minimap',locked,248,-190,280,function()
mm:SetLocked(not locked)
Render('Minimap', 'General')
end)
AddButton('Reset Minimap Position', 248, -235, 280, function()
mm:ResetPosition()
Render('Minimap', 'General')
end)
local scale = ns.ScaleManager and ns.ScaleManager:GetModuleScale('Minimap') or 1
AddButton(('Minimap Scale: %d%% (Open Scaling)'):format(math.floor(scale * 100 + .5)),
248, -280, 350, function()
Render('General', 'Scaling')
end)
local followTheme = settings.followTheme ~= false
AddToggle('Follow Active Theme',followTheme,
248, -325, 280, function()
mm:SetFollowTheme(not followTheme)
Render('Minimap', 'General')
end)
AddChoice('Shape',mm:GetShape(),{{'Circle','Circle'},{'Square','Square'}},248,-370,350,
function(value)
mm:SetShape(value)
Render('Minimap', 'General')
end)
local note = RegisterWidget(Label(frame,
'Scale uses General / Scaling. City borders follow the applied theme.',
11, .80, .76, .69))
note:SetPoint('TOPLEFT', 248, -425)
end
end
elseif category == 'General' and subpage == 'Modules' then
frame.accentPreview:Hide()
accentText:Hide()
previewTitle:SetText('')
local manager = ns.ModuleManager
if not manager then
info:SetText('Module Manager is not loaded. Check ArmoryPrototype.toc.')
else
manager:Initialize()
info:SetText('Stage module preferences, then Apply. Other modules may require a manual reload.')
-- ============================================================
-- DYNAMIC MODULE REGISTRY
--
-- Automatically includes all registered modules.
-- Keeps implemented modules first and sorts alphabetically.
-- New modules no longer require SettingsPanel changes.
-- ============================================================

local moduleOrder = {}

for moduleID in pairs(manager:GetModules()) do
    table.insert(moduleOrder, moduleID)
end

table.sort(moduleOrder, function(a, b)

    local moduleA = manager:GetModule(a)
    local moduleB = manager:GetModule(b)

    if moduleA.implemented ~= moduleB.implemented then
        return moduleA.implemented
    end

    return moduleA.name < moduleB.name

end)
local pageSize = 5
local totalPages = math.max(1, math.ceil(#moduleOrder / pageSize))
frame.modulePage = math.max(1, math.min(frame.modulePage or 1, totalPages))
local function changePage(value)
 frame.modulePage=value
 Render('General','Modules')
end
local startIndex = (frame.modulePage - 1) * pageSize + 1
for index = startIndex, math.min(startIndex + pageSize - 1, #moduleOrder) do
local moduleID = moduleOrder[index]
local module = manager:GetModule(moduleID)
if module then
local row = index - startIndex
local y = -165 - row * 76
local card = RegisterWidget(CreateCard(frame, 248, y, 688, 69, 0.085, 0.095, 0.11))
local runtime = manager:IsEnabled(moduleID)
local title = Label(card, module.name .. (module.implemented and
  (runtime and ' (active)' or ' (inactive)') or ''), 13, 0.95, 0.90, 0.78)
title:SetPoint('TOPLEFT', 12, -8)
local description = Label(card, module.description, 11, 0.74, 0.73, 0.69)
description:SetPoint('TOPLEFT', 12, -30)
description:SetWidth(470)
description:SetJustifyH('LEFT')
if module.implemented then
local enabled = manager:GetPendingEnabled(moduleID)
local toggle = AddToggle('Preference',enabled,0,0,154,
function()
manager:SetPendingEnabled(moduleID, not manager:GetPendingEnabled(moduleID))
Render('General', 'Modules')
end,card)
toggle:ClearAllPoints()
toggle:SetPoint('RIGHT', -12, 0)
else
local coming = Label(card, 'COMING SOON', 12, 0.70, 0.61, 0.43)
coming:SetPoint('RIGHT', -16, 0)
end
end
end
local prev = AddButton('Previous', 248, -558, 120, function()
changePage(math.max(1, frame.modulePage - 1))
end)
prev:SetDisabledState(frame.modulePage == 1)
local nextBtn = AddButton('Next', 382, -558, 120, function()
changePage(math.min(totalPages, frame.modulePage + 1))
end)
nextBtn:SetDisabledState(frame.modulePage == totalPages)
local pageLabel = RegisterWidget(Label(frame,
('Page %d of %d'):format(frame.modulePage, totalPages), 11, 0.80, 0.77, 0.69))
pageLabel:SetPoint('TOPLEFT', 520, -565)
ns.Pagination.Attach(contentScroll,{
 getPage=function() return frame.modulePage end,
 getCount=function() return totalPages end,
 onChange=changePage,
})
AddButton('Reset Module Defaults', 695, -540, 235, function()
  manager:ResetPendingDefaults()
  Render('General', 'Modules')
end)
AddToggle('Reload Confirmation',not manager:GetSuppressReloadPrompt(),
  695, -572, 235, function()
  manager:SetSuppressReloadPrompt(not manager:GetSuppressReloadPrompt())
  Render('General', 'Modules')
end)

end
elseif category == 'Developer Tools' then
frame.accentPreview:Hide()
accentText:Hide()
previewTitle:SetText('')
if subpage == 'Performance' then
info:SetText('Resource monitoring and developer diagnostics.')
AddButton('Open Resource Monitor', 248, -175, 220, function()
if SlashCmdList and SlashCmdList.ARMORYPERF then SlashCmdList.ARMORYPERF() end
end)
local devOn = ns.GetSetting('developerMode') == true
local devBtn = AddToggle('Developer Mode',devOn,248,-215,220,function()
ns.SetSetting('developerMode', not devOn)
Render('Developer Tools', 'Performance')
end)
devBtn:SetSelected(devOn)
elseif subpage == 'Module Profiler' then
info:SetText('Measure execution times for instrumented addon functions.')
local profiler = ns.ModuleProfiler
if profiler then
local profOn = profiler:IsEnabled()
local pBtn = AddToggle('Module Profiling',profOn,248,-175,220,function()
profiler:SetEnabled(not profOn)
Render('Developer Tools', 'Module Profiler')
end)
pBtn:SetSelected(profOn)
local allStats = profiler:GetAllStats()
local orderedModules = {'Character.Refresh', 'Character.Header', 'Character.Equipment', 'Character.GearAudit', 'Character.Attributes', 'Character.Stats'}
local row = 0
for _, modName in ipairs(orderedModules) do
local stats = allStats[modName]
if stats then
row = row + 1
local yPos = -225 - ((row - 1) * 32)
AddButton(('%s (%d calls)'):format(modName, stats.calls), 248, yPos, 240, function() end):SetDisabledState(true)
AddButton(('Avg: %.3f ms | Max: %.3f ms'):format(stats.average, stats.maximum), 500, yPos, 245, function() end):SetDisabledState(true)
end
end
if row == 0 then
AddButton('No profiling data recorded (open Character Sheet while ON)', 248, -225, 440, function() end):SetDisabledState(true)
end
AddButton('Reset Profiler Counters', 248, -460, 220, function()
profiler:Reset()
Render('Developer Tools', 'Module Profiler')
end)
AddButton('Refresh Results', 485, -460, 180, function()
Render('Developer Tools', 'Module Profiler')
end)
else
info:SetText('Module Profiler is not loaded. Check the TOC.')
end
elseif subpage == 'Bug Catcher' then
local catcher = ns.BugCatcher
if catcher then
local errors = catcher:GetErrors()
info:SetText('Bug Catcher | Recorded errors: ' .. catcher:GetErrorCount())
AddToggle('Error Capture',catcher:IsEnabled(),248,-175,220,function() end):SetDisabledState(true)
local first = math.max(1, #errors - 3)
local row = 0
for i = #errors, first, -1 do
local entry = errors[i]
row = row + 1
local errorIndex = i
AddButton(entry.module .. ' (' .. entry.count .. 'x)', 248, -220 - ((row - 1) * 38), 280, function()
local selected = errors[errorIndex]
if selected then ShowErrorDetails(selected) end
end)
end
if #errors == 0 then
AddButton('No errors recorded', 248, -220, 280, function() end):SetDisabledState(true)
end
AddButton('Clear Errors', 248, -410, 180, function()
catcher:Clear()
Render('Developer Tools', 'Bug Catcher')
end)
AddButton('Refresh Errors', 445, -410, 180, function()
Render('Developer Tools', 'Bug Catcher')
end)
if catcher:IsEnabled() then
AddButton('Generate Test Error', 248, -455, 220, function()
catcher:Record('BugCatcher.Test', 'TEST ERROR: Diagnostic system verification')
Render('Developer Tools', 'Bug Catcher')
end)
AddButton('Test Exception Handling', 485, -455, 220, function()
local passed, message = catcher:TestException()
Render('Developer Tools', 'Bug Catcher')
info:SetText((passed and '|cff00ff00PASS|r: ' or '|cffff4444FAIL|r: ') .. message)
end)
end
else
info:SetText('Bug Catcher is not loaded. Check the TOC.')
end
elseif subpage == 'Debug Log' then
local log = ns.DebugLog
if log then
frame.debugLogFilter = frame.debugLogFilter or 'ALL'
local filter = frame.debugLogFilter
local entries = log:GetEntries(filter)
info:SetText('Debug Log | ' .. log:GetCount() .. ' total entries | Filter: ' .. filter)
local logOn = log:IsEnabled()
local lBtn = AddToggle('Debug Logging',logOn,248,-175,220,function()
log:SetEnabled(not logOn)
Render('Developer Tools', 'Debug Log')
end)
lBtn:SetSelected(logOn)
AddChoice('Filter',filter,{{'ALL','All'},{'INFO','Info'},{'WARNING','Warning'},{'ERROR','Error'},{'PERFORMANCE','Performance'}},485,-175,180,function(value)
frame.debugLogFilter = value
Render('Developer Tools', 'Debug Log')
end)
local row = 0
local first = math.max(1, #entries - 3)
for i = #entries, first, -1 do
local entry = entries[i]
row = row + 1
local selectedEntry = entry
AddButton(entry.timestamp .. ' [' .. entry.level .. '] ' .. entry.module, 248, -225 - ((row - 1) * 38), 480, function()
info:SetText('[' .. selectedEntry.level .. '] ' .. selectedEntry.module .. '\n' .. selectedEntry.message)
end)
end
if #entries == 0 then
AddButton('No log entries recorded', 248, -225, 300, function() end):SetDisabledState(true)
end
AddButton('Clear Log', 248, -415, 180, function()
log:Clear()
Render('Developer Tools', 'Debug Log')
end)
AddButton('Refresh Log', 445, -415, 180, function()
Render('Developer Tools', 'Debug Log')
end)
else
info:SetText('Debug Log module not loaded. Check ArmoryPrototype.toc.')
end
elseif subpage == 'Garbage Collection' then
info:SetText('Auto GC controls are currently in the Resource Monitor.')
AddButton('Open Resource Monitor', 248, -175, 220, function()
if SlashCmdList and SlashCmdList.ARMORYPERF then SlashCmdList.ARMORYPERF() end
end)
end
end
if category ~= 'Appearance' then ns.ApplyTheme() end
if RefreshFooter then RefreshFooter() end
if applyFooter then
applyFooter:SetDisabledState((category == 'Appearance' and ns.ThemeManager
and not ns.ThemeManager:HasPendingChanges())
or (category == 'General' and subpage == 'Scaling' and ns.ScaleManager
and not ns.ScaleManager:HasPendingChanges())
or (category == 'General' and subpage == 'Modules' and ns.ModuleManager
and not ns.ModuleManager:HasPendingChanges())
or (category == 'Bags' and (subpage == 'Inventory' or subpage == 'Recent Items'
or subpage == 'Item Locations' or subpage == 'Item Indicators')))
end
UpdateContentLayout(pageChanged)
end
-- ============================================================
-- LEFT SIDEBAR NAVIGATION WITH TREE CONNECTORS
-- ============================================================
navScroll = CreateFrame('ScrollFrame', nil, frame, 'UIPanelScrollFrameTemplate')
navScroll:SetPoint('TOPLEFT', 22, -88)
navScroll:SetPoint('BOTTOMLEFT', 22, 96)
navScroll:SetWidth(206)
navScroll:EnableMouseWheel(true)
if navScroll.ScrollBar then
  navScroll.ScrollBar:ClearAllPoints()
  navScroll.ScrollBar:SetPoint('TOPRIGHT', navScroll, 'TOPRIGHT', -2, -16)
  navScroll.ScrollBar:SetPoint('BOTTOMRIGHT', navScroll, 'BOTTOMRIGHT', -2, 16)
end

navChild = CreateFrame('Frame', nil, navScroll)
navChild:SetSize(184, 1)
navScroll:SetScrollChild(navChild)

navScroll:SetScript('OnMouseWheel', function(self, delta)
  local sb = self.ScrollBar
  if not sb or not sb:IsShown() then return end
  local cur = self:GetVerticalScroll()
  local minVal, maxVal = sb:GetMinMaxValues()
  local step = 30
  local nextVal = math.max(minVal, math.min(maxVal, cur - (delta * step)))
  self:SetVerticalScroll(nextVal)
end)

local expanded = {}
local navItems = {}
navPool = {}
local function ClearNav()
  for _, item in ipairs(navItems) do item:Hide() end
  wipe(navItems)
end
local function NavItem(key, kind)
  local item = navPool[key]
  if item then return item end
  item = CreateFrame('Button', nil, navChild)
  item.navKind = kind
  if kind == 'category' then
    item:SetSize(180, 28)
    item.activeBg = item:CreateTexture(nil, 'BACKGROUND')
    item.activeBg:SetAllPoints()
    SetColor(item.activeBg, ThemeTokens().navSelectedCategory)
    item.activeBg:Hide()
    local hl = item:CreateTexture(nil, 'HIGHLIGHT')
    hl:SetAllPoints()
    SetColor(hl, ThemeTokens().navHover)
    item.highlight = hl
    item.arrow = Label(item, '', 11, 0.86, 0.72, 0.42)
    item.arrow:SetPoint('LEFT', 6, 0)
    item.caption = Label(item, '', 13)
    item.caption:SetPoint('LEFT', 22, 0)
    ns.ApplyBorder(item, 0.65, 0.50, 0.24, 0)
  else
    item:SetSize(162, 25)
    local branch = item:CreateTexture(nil, 'ARTWORK')
    branch:SetPoint('LEFT', -10, 0)
    branch:SetSize(8, 1)
    SetColor(branch, ThemeTokens().border)
    branch._themeRole = 'border'
    ns.ThemeSurfaces[branch] = true
    item.branch = branch
    item.activeBg = item:CreateTexture(nil, 'BACKGROUND')
    item.activeBg:SetAllPoints()
    SetColor(item.activeBg, ThemeTokens().navSelectedSub)
    item.activeBg:Hide()
    local subHl = item:CreateTexture(nil, 'HIGHLIGHT')
    subHl:SetAllPoints()
    SetColor(subHl, ThemeTokens().navHover)
    item.highlight = subHl
    item.caption = Label(item, '', 12)
    item.caption:SetPoint('LEFT', 8, 0)
    ns.ApplyBorder(item, 0.65, 0.50, 0.24, 0.90)
  end
  item.caption:SetJustifyH('LEFT')
  item.caption:SetWordWrap(false)
  item:SetScript('OnEnter', function(self)
    if GameTooltip then
      GameTooltip:SetOwner(self, 'ANCHOR_RIGHT')
      GameTooltip:SetText(self.caption:GetText())
      GameTooltip:Show()
    end
  end)
  item:SetScript('OnLeave', function() if GameTooltip then GameTooltip:Hide() end end)
  navPool[key] = item
  local itemWidth = math.max(1, navChild:GetWidth() - (kind == 'sub' and 18 or 0))
  item:SetWidth(itemWidth)
  item.caption:SetWidth(math.max(1, itemWidth - (kind == 'sub' and 12 or 26)))
  return item
end
local navSpine = CreateFrame('Frame', nil, navChild)
local spineTex = navSpine:CreateTexture(nil, 'ARTWORK')
spineTex:SetAllPoints()
SetColor(spineTex, ThemeTokens().border)
spineTex._themeRole = 'border'
ns.ThemeSurfaces[spineTex] = true
navSpine:Hide()
local function RebuildNav()
  ClearNav()
  navSpine:Hide()
  local tokens = ThemeTokens()
  local y = 0
  for _, entry in ipairs(nav) do
    local category = entry[1]
    local isOpen = expanded[category] == true
    local isCatActive = activeCategory == category
    local catBtn = NavItem('cat:' .. category, 'category')
    catBtn:ClearAllPoints()
    catBtn:SetPoint('TOPLEFT', 0, y)
    catBtn.arrow:SetText(isOpen and 'v' or '>')
    catBtn.arrow:SetTextColor(unpack(isCatActive and tokens.accentText or tokens.muted))
    catBtn.caption:SetText(category)
    catBtn.caption:SetTextColor(unpack(isCatActive and tokens.accentText or tokens.text))
    SetColor(catBtn.activeBg, tokens.navSelectedCategory)
    SetColor(catBtn.highlight, tokens.navHover)
    catBtn.activeBg:SetShown(isCatActive)
    local categoryBorder = isCatActive and tokens.navActiveBorder or tokens.border
    ns.ApplyBorder(catBtn, categoryBorder[1], categoryBorder[2], categoryBorder[3],
      isCatActive and 0.65 or 0)
    catBtn:SetScript('OnClick', function()
      local wasOpen = expanded[category]
      wipe(expanded)
      if not wasOpen then expanded[category] = true end
      Render(category, entry[2][1])
      RebuildNav()
    end)
    catBtn:Show()
    navItems[#navItems + 1] = catBtn
    y = y - 30
    if isOpen then
      local subs = entry[2]
      local startY = y
      for _, sub in ipairs(subs) do
        local isSubActive = isCatActive and activeSubpage == sub
        local subBtn = NavItem('sub:' .. category .. ':' .. sub, 'sub')
        subBtn:ClearAllPoints()
        subBtn:SetPoint('TOPLEFT', 18, y)
        subBtn.caption:SetText(sub)
        subBtn.caption:SetTextColor(unpack(isSubActive and tokens.accentText or tokens.muted))
        SetColor(subBtn.activeBg, tokens.navSelectedSub)
        SetColor(subBtn.highlight, tokens.navHover)
        subBtn.activeBg:SetShown(isSubActive)
        local subBorder = isSubActive and tokens.navActiveBorder or tokens.border
        ns.ApplyBorder(subBtn, subBorder[1], subBorder[2], subBorder[3],
          isSubActive and subBorder[4] or 0)
        subBtn:SetScript('OnClick', function()
          Render(category, sub)
          RebuildNav()
        end)
        subBtn:Show()
        navItems[#navItems + 1] = subBtn
        y = y - 27
      end
      local spineHeight = (#subs * 27) - 13
      if spineHeight > 0 then
        navSpine:ClearAllPoints()
        navSpine:SetPoint('TOPLEFT', 8, startY + 2)
        navSpine:SetSize(1, spineHeight)
        navSpine:Show()
      end
    end
  end
  local totalHeight = math.max(1, math.abs(y) + 6)
  navChild:SetHeight(totalHeight)
  navScroll:UpdateScrollChildRect()
  local maxScroll = math.max(0, totalHeight - navScroll:GetHeight())
  if navScroll:GetVerticalScroll() > maxScroll then
    navScroll:SetVerticalScroll(maxScroll)
  end
end

local initialCat = ns.GetSetting('settingsPage') or 'Stat Priority'
expanded[initialCat] = true
RebuildNav()

-- ============================================================
-- FOOTER ACTION BAR (Reset Page | Apply | Close)
-- ============================================================
footer = Label(frame, '', 10, .70, .70, .72)
footer:SetPoint('LEFT', resetButton, 'RIGHT', 12, 0)
footer:SetWidth(430)
footer:SetJustifyH('LEFT')
footer:SetWordWrap(false)
local function FooterColor(value)
local r,g,b=.86,.67,.32
if ns.GetAccentColor then
local ar,ag,ab=ns.GetAccentColor()
if type(ar)=='number' and type(ag)=='number' and type(ab)=='number' then
r,g,b=ar,ag,ab
end
end
local function channel(v)
return math.floor(math.max(0,math.min(1,v))*255+.5)
end
return ('|cff%02x%02x%02x%s|r'):format(channel(r),channel(g),channel(b),value)
end
RefreshFooter = function()
local version = 'Unknown'
if C_AddOns and C_AddOns.GetAddOnMetadata then
version = C_AddOns.GetAddOnMetadata(addonName,'Version') or version
elseif GetAddOnMetadata then
version = GetAddOnMetadata(addonName,'Version') or version
end
local profile = 'Default'
if ns.ProfileManager and ns.ProfileManager.GetActiveProfileName then
profile = ns.ProfileManager:GetActiveProfileName() or profile
end
local theme = 'Modern Armory'
if ns.ThemeManager then
local id=ns.ThemeManager:GetActiveThemeID()
local record=ns.ThemeManager.themes and ns.ThemeManager.themes[id]
theme=(record and record.name) or id or theme
local mode=ns.GetSetting and ns.GetSetting('theme')
if mode=='autorace' then theme=theme..' (Auto Race)'
elseif mode=='autofaction' then theme=theme..' (Auto Faction)' end
end
local function compact(value,limit)
value=tostring(value)
if #value>limit then return value:sub(1,limit-3)..'...' end
return value
end
footer:SetText('Addon Version: '..FooterColor(compact(version,18))..
'  |  Profile: '..FooterColor(compact(profile,18))..
'  |  Theme: '..FooterColor(compact(theme,25)))
end
RefreshFooter()
local function ApplyProfileSetting(action)
  local pm=ns.ProfileManager
  local name=pm and pm:GetActiveProfileName()
  local category,subpage=activeCategory,activeSubpage
  if name=='Default' then
    info:SetText('Default is read-only. Duplicate it to change profile settings.')
    return
  end
  local function applyChange()
    if pm and pm:GetActiveProfileName()~=name then
      info:SetText('Active profile changed; settings were not applied.')
      return
    end
    action()
    if name then
      local saved,message=pm:SaveCurrentToProfile(name,true)
      if not saved then info:SetText(message or 'Unable to save profile settings.');return end
    end
    Render(category,subpage)
  end
  if name and pm:IsSharedProfile(name) then
    frame:ShowSharedProfilePrompt(name,applyChange)
  else
    applyChange()
  end
end
closeFooter = StyledButton(frame, 'Close', 95, 28, false, function() frame:Hide() end)
closeFooter:SetPoint('BOTTOMRIGHT', -18, 13)
applyFooter = StyledButton(frame, 'Apply', 95, 28, true, function()
if activeCategory == 'General' and activeSubpage == 'Modules' and ns.ModuleManager then
local manager=ns.ModuleManager
local pm=ns.ProfileManager
local name=pm and pm:GetActiveProfileName()
local function applyModules(confirmed)
  local ok,message=manager:ApplyPending(confirmed)
  if not ok then
    info:SetText(message or 'No module changes applied.')
    return
  end
  Render('General','Modules')
  if manager:NeedsReload() then
    info:SetText('Module preferences saved. Reload manually to complete remaining changes.')
    if not manager:GetSuppressReloadPrompt() then frame:ShowModuleReloadPrompt() end
  end
end
if name and pm:IsSharedProfile(name) then
  frame:ShowSharedProfilePrompt(name,function()
    if pm:GetActiveProfileName()==name then applyModules(true)
    else info:SetText('Active profile changed; module changes were not applied.') end
  end)
else
  applyModules(false)
end
  elseif activeCategory == 'Cast Bars' and ns.CastBars then
  ApplyProfileSetting(function() ns.CastBars:ApplyAppearancePreview() end)
  elseif activeCategory == 'General' and activeSubpage == 'Scaling' and ns.ScaleManager then
ApplyProfileSetting(function() ns.ScaleManager:ApplyPending() end)
elseif activeCategory == 'Appearance' and ns.ThemeManager then
if ns.ThemeManager:HasPendingChanges() and not ns.ThemeManager:ApplyPending() then
  info:SetText('Could not apply this appearance selection. Your saved preferences were kept.')
  return
end
else
ns.ApplyTheme()
end
if ns.panel and ns.panel:IsShown() then ns.Refresh() end
if RefreshFooter then RefreshFooter() end
Render(activeCategory, activeSubpage)
end)
applyFooter:SetPoint('RIGHT', closeFooter, 'LEFT', -8, 0)
resetPageFooter = StyledButton(frame, 'Reset Page', 105, 28, false, function()
if activeCategory == 'Stat Priority' then
local specIndex = GetSpecialization()
local specID = specIndex and GetSpecializationInfo(specIndex) or 0
ArmoryPrototypeDB = ArmoryPrototypeDB or {}
ArmoryPrototypeDB.priorityMode = 'recommended'
ArmoryPrototypeDB.orders = ArmoryPrototypeDB.orders or {}
ArmoryPrototypeDB.orders[specID] = ns.DefaultOrder()
if ns.panel and ns.panel:IsShown() then ns.Refresh() end
Render('Stat Priority', 'Recommended')
  elseif activeCategory == 'Cast Bars' and ns.CastBars then
  ns.CastBars:ResetAppearanceUnit((activeSubpage or 'Player'):lower())
  Render('Cast Bars',activeSubpage)
  elseif activeCategory == 'General' and activeSubpage == 'Modules' and ns.ModuleManager then
ns.ModuleManager:ResetPendingDefaults()
Render('General', 'Modules')
elseif activeCategory == 'General' and activeSubpage == 'Scaling' and ns.ScaleManager then
ApplyProfileSetting(function() ns.ScaleManager:ResetAllToDefaults() end)
elseif activeCategory == 'Appearance' then
if ns.ThemeManager then ns.ThemeManager:ResetPreview() end
Render('Appearance', activeSubpage or 'Themes')
elseif activeCategory == 'Bags' and activeSubpage == 'Item Locations' and ns.ItemLocations then
ns.ItemLocations:ResetPreferences()
Render('Bags','Item Locations')
elseif activeCategory == 'Bags' and activeSubpage == 'Categories' then
if frame.ResetCategoryPreferences then frame:ResetCategoryPreferences()
else info:SetText('Category settings are unavailable.') end
elseif activeCategory == 'Bags' and (activeSubpage == 'Recent Items' or activeSubpage == 'Item Indicators')
 and ns.InventoryCategories then
local defaults
if activeSubpage == 'Recent Items' then
 defaults={recentLabels=false,recentHighlight=false,recentCategory=true,recentDuration=600}
else
 defaults={indicatorItemLevel=false,indicatorBoe=false,indicatorBoa=false,
  indicatorWarbound=false,indicatorQuest=false,indicatorJunk=false}
end
for key,value in pairs(defaults) do
 local ok,message=ns.InventoryCategories:SetLayoutOption(key,value)
 if not ok then print('Armory: '..tostring(message));return end
end
if activeSubpage=='Recent Items' and ns.InventoryData then ns.InventoryData:SetRecentTrackingEnabled(true) end
if ns.InventoryWindow then ns.InventoryWindow:Refresh(false,false) end
Render('Bags',activeSubpage)
elseif activeCategory == 'Whispers' and ns.WhisperManager then
local savedHistory = ArmoryPrototypeDB and ArmoryPrototypeDB.whispers and ArmoryPrototypeDB.whispers.history
ArmoryPrototypeDB.whispers = { history = savedHistory or {} }
ns.WhisperManager:GetSettings()
if ns.WhisperWindow then ns.WhisperWindow:RefreshAll() end
Render('Whispers', activeSubpage or 'General')
end
end)
resetPageFooter:SetPoint('RIGHT', applyFooter, 'LEFT', -8, 0)
-- Reload dialog appears only when an actual batch was saved.
local moduleDialog=CreateFrame('Frame',nil,UIParent)
moduleDialog:SetSize(470,205)
moduleDialog:SetPoint('CENTER')
moduleDialog:SetFrameStrata('FULLSCREEN_DIALOG')
moduleDialog:SetFrameLevel(200)
moduleDialog:EnableMouse(true)
local dialogBg=moduleDialog:CreateTexture(nil,'BACKGROUND')
dialogBg:SetAllPoints()
dialogBg:SetColorTexture(.07,.08,.10,.98)
ns.ApplyBorder(moduleDialog, 0.86, 0.67, 0.32, 0.95)
local dialogTitle=Label(moduleDialog,'Module Changes Saved',16,1,.82,.45)
dialogTitle:SetPoint('TOPLEFT',18,-18)
local dialogText=Label(moduleDialog,
'Module preferences saved. Reload to apply supported module changes.',12,.92,.9,.85)
dialogText:SetPoint('TOPLEFT',18,-55)
local disclaimer=Label(moduleDialog,
'Checking this hides future reminders; reload manually when needed.',11,1,.7,.45)
disclaimer:SetPoint('TOPLEFT',18,-106)
local suppress=false
local dialogControls = ns.SettingsControls.CreateFactory(moduleDialog)
local suppressToggle
suppressToggle = dialogControls.CreateToggle("Don't show again",false,18,-75,420,function()
 suppress=not suppress
 suppressToggle:SetSelected(suppress)
end)
-- Secure macro reload button avoids ADDON_ACTION_BLOCKED warnings on /reload
  local reloadNow = CreateFrame('Button', 'ArmoryPrototypeReloadNowButton', moduleDialog, 'SecureActionButtonTemplate')
  reloadNow:SetSize(135, 28)
  reloadNow:SetPoint('BOTTOMLEFT', 18, 18)
  reloadNow:SetFrameStrata('FULLSCREEN_DIALOG')
  reloadNow:SetFrameLevel(moduleDialog:GetFrameLevel() + 10)
  reloadNow:SetAttribute('type', 'macro')
  reloadNow:SetAttribute('macrotext', '/reload')
  reloadNow:RegisterForClicks('LeftButtonUp', 'LeftButtonDown')

  local rnBg = reloadNow:CreateTexture(nil, 'BACKGROUND')
  rnBg:SetAllPoints()
  rnBg:SetColorTexture(0.28, 0.22, 0.11, 0.96)
  ns.ApplyBorder(reloadNow, 0.86, 0.67, 0.32, 0.95)

  local rnHl = reloadNow:CreateTexture(nil, 'HIGHLIGHT')
  rnHl:SetAllPoints()
  rnHl:SetColorTexture(1, 0.85, 0.45, 0.14)

  local rnLbl = Label(reloadNow, 'Reload Now', 12, 1, 0.92, 0.65)
  rnLbl:SetPoint('CENTER', 0, 0)

  reloadNow:SetScript('PreClick', function()
    ns.ModuleManager:SetSuppressReloadPrompt(suppress)
  end)

local reloadLater=StyledButton(moduleDialog,'Reload Later',135,28,false,function()
ns.ModuleManager:SetSuppressReloadPrompt(suppress)
moduleDialog:Hide()
end)
reloadLater:SetPoint('LEFT',reloadNow,'RIGHT',12,0)
moduleDialog:Hide()
frame.ShowModuleReloadPrompt=function()
suppress=false
suppressToggle:SetSelected(false)
moduleDialog:Show()
end
frame:HookScript('OnHide', function()
if ns.ModuleManager then ns.ModuleManager:DiscardPending() end
if frame.profileNameDialog then frame.profileNameDialog:Hide() end
if frame.sharedProfileDialog then frame.sharedProfileDialog.onConfirmed=nil;frame.sharedProfileDialog:Hide() end
  if ns.CastBars then ns.CastBars:DiscardAppearancePreview() end
  if castPreview then castPreview:Hide() end
if ns.ScaleManager then ns.ScaleManager:DiscardPreview() end
if ns.ThemeManager then ns.ThemeManager:DiscardPreview() end
end)
frame:SetScript('OnShow', function()
if ns.ModuleManager then ns.ModuleManager:BeginChanges() end
if ns.ScaleManager then ns.ScaleManager:BeginPreview() end
if ns.ThemeManager then ns.ThemeManager:BeginPreview() end
if RefreshFooter then RefreshFooter() end
local cat = ns.GetSetting('settingsPage') or 'Stat Priority'
local defaultSub = nil
for _, entry in ipairs(nav) do
if entry [1] == cat then
defaultSub = (activeCategory == cat and activeSubpage) or entry [2] [1]
break
end
end
wipe(expanded)
expanded[cat] = true
Render(cat, defaultSub)
RebuildNav()
end)
function frame:NavigateToPage(category,subpage)
  local validCategory,validSubpage=false,false
  for _,entry in ipairs(nav) do
    if entry[1]==category then
      validCategory=true
      for _,candidate in ipairs(entry[2]) do
        if candidate==subpage then validSubpage=true;break end
      end
      break
    end
  end
  if not validCategory or not validSubpage then return false end
  wipe(expanded)
  expanded[category]=true
  Render(category,subpage)
  RebuildNav()
  return true
end
function frame:RefreshThemeChoices()
  if self:IsShown() and activeCategory == 'Appearance' then
    Render(activeCategory, activeSubpage)
  end
end
function frame:ApplyThemePalette(tokens)
  Controls.RefreshTheme(tokens)
  RebuildNav()
end
local resizeHandle = CreateFrame('Button', nil, frame)
resizeHandle:SetSize(14, 14)
resizeHandle:SetPoint('BOTTOMRIGHT', -2, 2)
local resizeMark = Label(resizeHandle, '/', 14, .86, .67, .32)
resizeMark:SetPoint('CENTER', 0, 0)
ns.WindowResize:Setup(resizeHandle, frame, {
 onCombat=function() print('Armory: Exit combat before resizing Settings.') end,
 onStop=function()
  preferredWidth,preferredHeight=frame:GetWidth(),frame:GetHeight()
  FitWindow()
 end,
})
frame.resizeHandle = resizeHandle
if ns.ProfileManager and type(ns.ProfileManager.ApplyProfile)=='function' then
 hooksecurefunc(ns.ProfileManager,'ApplyProfile',function()
  if frame:IsShown() then Render(activeCategory,activeSubpage) end
 end)
end
FitWindow()
frame:Hide()
return frame
end
function ns.OpenSettings()
local frame = Build()
if frame:IsShown() then frame:Hide() else frame:Show() end
end
function ns.OpenSettingsPage(category,subpage)
local frame=Build()
if not frame:NavigateToPage(category,subpage) then return false end
if not frame:IsShown() then frame:Show() end
return true
end
SLASH_ARMORYSETTINGS1 = '/armorysettings'
SlashCmdList.ARMORYSETTINGS = function() ns.OpenSettings() end