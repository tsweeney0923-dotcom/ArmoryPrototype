-- Extracted from original working source.
local addonName, ns = ...

-- Builds the main ArmoryPrototype window, model viewer, gear slots, and stat columns
function ns.Build()
  ns.panel = CreateFrame('Frame', 'ArmoryPrototypeWindow', UIParent)
  -- Register the Character Sheet for live scaling.
if ns.ScaleManager then
    ns.ScaleManager:RegisterFrame('CharacterSheet', ns.panel)
end
  table.insert(UISpecialFrames, 'ArmoryPrototypeWindow')
  ns.panel:SetSize(1050, 645)
  ns.panel:SetClampedToScreen(true)
  ns.panel:SetMovable(true)
  ns.panel:EnableMouse(true)
  ns.panel:RegisterForDrag('LeftButton')

  -- Restore saved window position or place in default upper-left spot
  if ArmoryPrototypeDB and ArmoryPrototypeDB.windowPos then
    local p, rp, x, y = unpack(ArmoryPrototypeDB.windowPos)
    ns.panel:SetPoint(p, UIParent, rp, x, y)
  else
    ns.panel:SetPoint('TOPLEFT', UIParent, 'TOPLEFT', 20, -100)
  end
  ns.panel:SetUserPlaced(false)

  ns.panel:SetScript('OnDragStart', ns.panel.StartMoving)
  ns.panel:SetScript('OnDragStop', function(self)
    self:StopMovingOrSizing()
    local p, _, rp, x, y = self:GetPoint()
    ArmoryPrototypeDB = ArmoryPrototypeDB or {}
    ArmoryPrototypeDB.windowPos = { p, rp, x, y }
  end)

  ns.EnableWindowFocus(ns.panel)
  ns.Backdrop(ns.panel)

  -- Top-Left Corner Faction Crest
  ns.panel.factionIcon = ns.panel:CreateTexture(nil, 'OVERLAY')
  ns.panel.factionIcon:SetSize(64, 64)
  ns.panel.factionIcon:SetPoint('CENTER', ns.panel, 'TOPLEFT', 8, -8)
  if ns.UpdateFactionIcon then
    ns.UpdateFactionIcon(ns.panel.factionIcon)
  end

  -- Top Header: Character Title, Subtitle, Equipped iLvl, iLvl Color Legend, and Close Button
  ns.panel.title = ns.Text(ns.panel, 23, {.94, .78, .47})
  ns.panel.title:SetPoint('TOPLEFT', 58, -20)
  ns.panel.subtitle = ns.Text(ns.panel, 11)
  ns.panel.subtitle:SetPoint('TOPLEFT', 58, -56)
  ns.panel.ilvl = ns.Text(ns.panel, 13, {.94, .78, .47})
  ns.panel.ilvl:SetPoint('TOPRIGHT', -55, -28)
  local ilvlLegend = ns.Text(ns.panel, 10, {0.75, 0.75, 0.75})
  ilvlLegend:SetPoint('TOPRIGHT', ns.panel.ilvl, 'BOTTOMRIGHT', 0, -4)
  ilvlLegend:SetText('iLvl vs Avg:  |cff1eff00+5 Upgrade|r   |cffffd100±4 Avg|r   |cffff4040-5 Low|r')

  local close = ns.Button(ns.panel, 'X', 30, 25)
  close:SetPoint('TOPRIGHT', -12, -12)
  close:SetScript('OnClick', function() ns.panel:Hide() end)

  -- Center 3D Player Model & Continuous Hold-to-Rotate Controls
  ns.model = CreateFrame('PlayerModel', nil, ns.panel)
  ns.model:SetSize(300, 420)
  ns.model:SetPoint('CENTER', -150, -15)
  if ns.model.SetUnit then ns.model:SetUnit('player') end

  local turnL = ns.Button(ns.panel, '<', 30, 25)
  turnL:SetPoint('BOTTOM', ns.model, 'BOTTOM', -25, -5)
  local turnR = ns.Button(ns.panel, '>', 30, 25)
  turnR:SetPoint('BOTTOM', ns.model, 'BOTTOM', 25, -5)

  local angle = 0
  local rotateDir = 0
  ns.model:SetScript('OnUpdate', function(self, elapsed)
    if rotateDir ~= 0 and self.SetFacing then
      angle = angle + (rotateDir * elapsed * 2.5)
      self:SetFacing(angle)
    end
  end)

  turnL:SetScript('OnMouseDown', function() rotateDir = -1 end)
  turnL:SetScript('OnMouseUp', function() rotateDir = 0 end)
  turnL:SetScript('OnLeave', function() rotateDir = 0 end)

  turnR:SetScript('OnMouseDown', function() rotateDir = 1 end)
  turnR:SetScript('OnMouseUp', function() rotateDir = 0 end)
  turnR:SetScript('OnLeave', function() rotateDir = 0 end)

  -- Left & Right Armor/Accessory Equipment Columns
  ns.panel.equipment = {}
  for _, item in ipairs(ns.slots) do
    local side, name, slot = unpack(item)
    local index = side == 1 and #ns.panel.equipment + 1 or #ns.panel.equipment - 7
    local x = side == 1 and 24 or 525
    local y = -105 - (index - 1) * 55

    local icon = ns.panel:CreateTexture(nil, 'ARTWORK')
    icon:SetSize(35, 35)
    icon:SetPoint('TOPLEFT', x, y)

    local label = ns.Text(ns.panel, 10)
    label:SetWidth(160)
    label:SetJustifyH('LEFT')
    label:SetPoint('LEFT', icon, 'RIGHT', 6, 0)

    local hit = CreateFrame('Button', nil, ns.panel)
    hit:SetAllPoints(icon)
    hit:SetScript('OnEnter', function(self)
      GameTooltip:SetOwner(self, 'ANCHOR_RIGHT')
      GameTooltip:SetInventoryItem('player', slot)
      GameTooltip:Show()
    end)
    hit:SetScript('OnLeave', function() GameTooltip:Hide() end)

    ns.panel.equipment[#ns.panel.equipment + 1] = {icon = icon, label = label, name = name, slot = slot}
  end

  -- Bottom Weapon Slots (Main Hand & Off Hand)
  for i, item in ipairs({{'Main Hand', 16}, {'Off Hand', 17}}) do
    local x = 230 + (i - 1) * 240
    local icon = ns.panel:CreateTexture(nil, 'ARTWORK')
    icon:SetSize(30, 30)
    icon:SetPoint('BOTTOMLEFT', x, 28)

    local label = ns.Text(ns.panel, 10)
    label:SetWidth(190)
    label:SetJustifyH('LEFT')
    label:SetPoint('LEFT', icon, 'RIGHT', 6, 0)

    local slot = item[2]
    local hit = CreateFrame('Button', nil, ns.panel)
    hit:SetAllPoints(icon)
    hit:SetScript('OnEnter', function(self)
      GameTooltip:SetOwner(self, 'ANCHOR_RIGHT')
      GameTooltip:SetInventoryItem('player', slot)
      GameTooltip:Show()
    end)
    hit:SetScript('OnLeave', function() GameTooltip:Hide() end)

    ns.panel.equipment[#ns.panel.equipment + 1] = {icon = icon, label = label, name = item[1], slot = slot}
  end

  -- Right Column Section 1: ATTRIBUTES (Health, Mana/Power, Primary Stat, Stamina)
  local attrTitle = ns.Text(ns.panel, 17, {.94, .78, .47})
  attrTitle:SetPoint('TOPLEFT', 770, -110)
  attrTitle:SetText('ATTRIBUTES')
  ns.panel.attrText = ns.Text(ns.panel, 11)
  ns.panel.attrText:SetPoint('TOPLEFT', 775, -142)
  ns.panel.attrText:SetWidth(255)
  ns.panel.attrText:SetJustifyH('LEFT')

  -- Right Column Section 2: SECONDARY STATS & Priority Controls
  local statsTitle = ns.Text(ns.panel, 17, {.94, .78, .47})
  statsTitle:SetPoint('TOPLEFT', 770, -195)
  statsTitle:SetText('SECONDARY STATS')
  for i = 1, 4 do
    local row = ns.Text(ns.panel, 12)
    row:SetPoint('TOPLEFT', 775, -228 - (i - 1) * 22)
    ns.rows[i] = row
  end

  -- Reusable status bars; one for each existing stat row.
  ns.panel.statBars = {}
  for i = 1, 4 do
    local row = ns.rows[i]
    row:ClearAllPoints()
    row:SetPoint('TOPLEFT', 775, -224 - (i - 1) * 23)
    row:SetWidth(246)
    local bar = CreateFrame('StatusBar', nil, ns.panel)
    bar:SetSize(246, 8)
    bar:SetPoint('TOPLEFT', 775, -239 - (i - 1) * 23)
    bar:SetStatusBarTexture('Interface\\TargetingFrame\\UI-StatusBar')
    bar:SetMinMaxValues(0, 1)
    bar:SetValue(0)
    local bg = bar:CreateTexture(nil, 'BACKGROUND')
    bg:SetAllPoints()
    bg:SetColorTexture(.10,.11,.13,.9)
    local marker = bar:CreateTexture(nil, 'OVERLAY')
    marker:SetSize(2,8)
    marker:SetPoint('RIGHT',bar,'RIGHT',0,0)
    marker:SetColorTexture(1,.72,.32,.9)
    ns.panel.statBars[i] = {bar=bar,marker=marker}
  end
  -- ============================================================
  -- STAT PRIORITY MODE TOGGLE
  -- Switches between specialization presets and custom ordering.
  -- Manual priority editing is handled in the Settings window.
  -- ============================================================
  local priorityToggle = ns.Button(
    ns.panel,
    'Priority: Recommended',
    190,
    29
  )

  priorityToggle:SetPoint('TOPLEFT', 775, -322)

  priorityToggle:SetScript('OnClick', function()
    ArmoryPrototypeDB = ArmoryPrototypeDB or {}
    local currentMode = ArmoryPrototypeDB.priorityMode or 'recommended'
    ArmoryPrototypeDB.priorityMode = currentMode == 'recommended' and 'custom' or 'recommended'
    ns.Refresh()
  end)

  ns.panel.priorityToggle = priorityToggle

  -- Right Column Section 3: GEAR AUDIT (Missing Enchants & Empty Sockets)
  local auditTitle = ns.Text(ns.panel, 17, {.94, .78, .47})
  auditTitle:SetPoint('TOPLEFT', 770, -372)
  auditTitle:SetText('GEAR AUDIT')
  ns.panel.auditText = ns.Text(ns.panel, 12)
  ns.panel.auditText:SetPoint('TOPLEFT', 775, -404)
  ns.panel.auditText:SetWidth(240)
  ns.panel.auditText:SetJustifyH('LEFT')

  -- Right Column Section 4: TRUE STAT VALUES (Diminishing Returns Breakdown)
  local tsvTitle = ns.Text(ns.panel, 17, {.94, .78, .47})
  tsvTitle:SetPoint('TOPLEFT', 770, -462)
  tsvTitle:SetText('TRUE STAT VALUES')
  ns.panel.tsvText = ns.Text(ns.panel, 11)
  ns.panel.tsvText:SetPoint('TOPLEFT', 775, -494)
  ns.panel.tsvText:SetWidth(240)
  ns.panel.tsvText:SetJustifyH('LEFT')

  -- ============================================================
  -- CHARACTER SHEET INITIALIZATION
  -- Priority configuration is now managed by Settings.
  -- ============================================================
  -- Do not refresh while building the initially hidden character sheet.
  -- Core/Events.lua refreshes immediately before the first Show(),
  -- and refreshes again when the character sheet is reopened.
  ns.panel:Hide()
end
