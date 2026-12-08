-- ============================================================================
-- ARMORY PROTOTYPE v0.1
-- Standalone, read-only character sheet.
-- No Blizzard frames are replaced, hidden, or modified.
-- ============================================================================

local addonName, ns = ...
local A = CreateFrame('Frame')
local panel, priorityPanel, model

-- ============================================================================
-- 1. CONSTANTS & SLOT DEFINITIONS
-- ============================================================================

-- Equipment column layout: { columnIndex (1=Left, 2=Right), displayName, inventorySlotID }
local slots = {
  {1, 'Head', 1},     {1, 'Neck', 2},      {1, 'Shoulders', 3}, {1, 'Back', 15},
  {1, 'Chest', 5},    {1, 'Shirt', 4},     {1, 'Tabard', 19},   {1, 'Wrists', 9},
  {2, 'Hands', 10},   {2, 'Waist', 6},     {2, 'Legs', 7},      {2, 'Feet', 8},
  {2, 'Finger 1', 11},{2, 'Finger 2', 12}, {2, 'Trinket 1', 13},{2, 'Trinket 2', 14},
}

-- Slots eligible for permanent enchantments in Midnight (slot 17 checked for weapon class)
local enchantableSlots = {
  [1]  = true, -- Head
  [3]  = true, -- Shoulders
  [5]  = true, -- Chest
  [7]  = true, -- Legs
  [8]  = true, -- Feet
  [11] = true, -- Finger 1
  [12] = true, -- Finger 2
  [16] = true, -- Main Hand
  [17] = true, -- Off Hand (weapons only; shields/frills excluded below)
}

-- Secondary stat keys and UI row references
local statNames = {'Haste', 'Mastery', 'Critical Strike', 'Versatility'}
local rows = {}

-- Maps Blizzard's specialization primaryStat index to display labels
local primaryStatLabels = {
  [1] = 'Strength',
  [2] = 'Agility',
  [4] = 'Intellect',
}

-- Diminishing returns brackets for secondary stat combat ratings
local drBrackets = {
  { limit = 30,  mult = 1.0 },
  { limit = 39,  mult = 0.9 },
  { limit = 47,  mult = 0.8 },
  { limit = 54,  mult = 0.7 },
  { limit = 66,  mult = 0.6 },
  { limit = 126, mult = 0.5 },
}

-- ============================================================================
-- 2. UI WIDGET HELPERS
-- ============================================================================

-- Creates a styled outlined FontString
local function Text(parent, size, color)
  local f = parent:CreateFontString(nil, 'OVERLAY', 'GameFontNormal')
  f:SetFont(STANDARD_TEXT_FONT, size, 'OUTLINE')
  f:SetTextColor(unpack(color or {0.92, 0.90, 0.82}))
  return f
end

-- Creates a standard UI panel button
local function Button(parent, label, w, h)
  local b = CreateFrame('Button', nil, parent, 'UIPanelButtonTemplate')
  b:SetSize(w, h)
  b:SetText(label)
  return b
end

-- Applies the dark background texture and gold top accent border to a frame
local function Backdrop(f)
  local bg = f:CreateTexture(nil, 'BACKGROUND')
  bg:SetAllPoints()
  bg:SetColorTexture(0.055, 0.065, 0.075, 0.96)

  local border = f:CreateTexture(nil, 'BORDER')
  border:SetPoint('TOPLEFT', 2, -2)
  border:SetPoint('TOPRIGHT', -2, -2)
  border:SetHeight(2)
  border:SetColorTexture(.55, .43, .24, .8)
end

-- ============================================================================
-- 3. SAVED VARIABLES & STAT PRIORITY HELPERS
-- ============================================================================

local blizzDefaultOrder = ns.blizzDefaultOrder or {'Critical Strike', 'Haste', 'Mastery', 'Versatility'}

-- Returns the default stat priority preset for the player's current specID (from SpecPresets.lua)
local function DefaultOrder()
  local specIndex = GetSpecialization()
  local specID = specIndex and GetSpecializationInfo(specIndex)
  local preset = (specID and ns.specPresets and ns.specPresets[specID]) or blizzDefaultOrder
  return {preset[1], preset[2], preset[3], preset[4]}
end

-- Returns whether secondary stats should sort by priority (true) or Blizzard default order (false)
local function IsPrioritySortEnabled()
  ArmoryPrototypeDB = ArmoryPrototypeDB or {}
  if ArmoryPrototypeDB.sortByPriority == nil then
    ArmoryPrototypeDB.sortByPriority = true
  end
  return ArmoryPrototypeDB.sortByPriority
end

-- Retrieves (or initializes) the saved stat priority list for the player's active specID
local function CurrentOrder()
  ArmoryPrototypeDB = ArmoryPrototypeDB or {}
  local specIndex = GetSpecialization()
  local specID = (specIndex and GetSpecializationInfo(specIndex)) or 0
  ArmoryPrototypeDB.orders = ArmoryPrototypeDB.orders or {}
  ArmoryPrototypeDB.orders[specID] = ArmoryPrototypeDB.orders[specID] or DefaultOrder()
  return ArmoryPrototypeDB.orders[specID]
end

-- ============================================================================
-- 4. CHARACTER ATTRIBUTE & STAT CALCULATION HELPERS
-- ============================================================================

-- Fetches current secondary stat percentages
local function GetStats()
  local crit = type(GetCritChance) == 'function' and GetCritChance() or 0
  local haste = type(GetHaste) == 'function' and GetHaste() or 0
  local mastery = type(GetMasteryEffect) == 'function' and GetMasteryEffect() or 0
  local vers = 0.0
  if type(GetCombatRatingBonus) == 'function' and type(CR_VERSATILITY_DAMAGE_DONE) == 'number' then
    vers = GetCombatRatingBonus(CR_VERSATILITY_DAMAGE_DONE) or 0.0
  end
  return {['Haste'] = haste, ['Mastery'] = mastery, ['Critical Strike'] = crit, ['Versatility'] = vers}
end

-- Calculates raw rating, effective rating after diminishing returns, and rating lost to DR
local function CalcTrueStat(crID)
  if type(GetCombatRating) ~= 'function' or type(GetCombatRatingBonus) ~= 'function' then
    return 0, 0, 0
  end
  local rating = GetCombatRating(crID) or 0
  local effectivePct = GetCombatRatingBonus(crID) or 0
  if rating <= 0 or effectivePct <= 0 then
    return rating, rating, 0
  end

  -- Reconstruct the unpenalized ("true") rating across DR brackets
  local truePct = 0
  local prevLimit = 0
  for _, b in ipairs(drBrackets) do
    local span = b.limit - prevLimit
    local maxEffectiveInBracket = span * b.mult
    if effectivePct > prevLimit + maxEffectiveInBracket then
      truePct = truePct + span
      prevLimit = b.limit
    else
      local rem = effectivePct - prevLimit
      truePct = truePct + (rem / b.mult)
      break
    end
  end

  local ratingPerPct = rating / truePct
  local effectiveRating = math.floor(effectivePct * ratingPerPct + 0.5)
  local lostRating = math.max(0, rating - effectiveRating)
  return rating, effectiveRating, lostRating
end

-- Formats all four secondary stats with diminishing returns status for the TRUE STAT VALUES panel
local function GetTrueStatsText()
  local defs = {
    { 'Crit',    CR_CRIT_SPELL or 11 },
    { 'Haste',   CR_HASTE_SPELL or 20 },
    { 'Mastery', CR_MASTERY or 26 },
    { 'Vers',    CR_VERSATILITY_DAMAGE_DONE or 29 },
  }
  local lines = {}
  for _, d in ipairs(defs) do
    local raw, eff, lost = CalcTrueStat(d[2])
    if lost > 0 then
      lines[#lines + 1] = ('%s: %d  |cffff6666(-%d DR)|r'):format(d[1], eff, lost)
    else
      lines[#lines + 1] = ('%s: %d  |cff888888(No DR)|r'):format(d[1], raw)
    end
  end
  return table.concat(lines, '\n')
end

-- Formats Max Health, Max Resource, Primary Stat, and Stamina for the ATTRIBUTES panel
local function GetAttributesText()
  local hp = UnitHealthMax('player') or 0
  local powerType, powerToken = UnitPowerType('player')
  local powerMax = UnitPowerMax('player', powerType) or 0
  local powerLabel = (powerToken and _G[powerToken]) or 'Resource'

  local specIndex = GetSpecialization()
  local primaryID = specIndex and select(6, GetSpecializationInfo(specIndex))
  if not primaryStatLabels[primaryID] then
    primaryID = 4 -- Fallback to Intellect if no spec selected
  end
  local primaryVal = select(2, UnitStat('player', primaryID)) or 0
  local stamVal = select(2, UnitStat('player', 3)) or 0

  return ('Health: %s   |   %s: %s\n%s: %s   |   Stamina: %s'):format(
    BreakUpLargeNumbers(hp),
    powerLabel,
    BreakUpLargeNumbers(powerMax),
    primaryStatLabels[primaryID],
    BreakUpLargeNumbers(primaryVal),
    BreakUpLargeNumbers(stamVal)
  )
end

-- ============================================================================
-- 5. EQUIPMENT TOOLTIP SCANNERS (ENCHANTS, GEMS, UPGRADE TRACKS)
-- ============================================================================

-- Reads permanent enchant text from an equipped item's tooltip
local function GetSlotEnchant(slot)
  if type(C_TooltipInfo) ~= 'table' or type(C_TooltipInfo.GetInventoryItem) ~= 'function' then
    return nil
  end
  local data = C_TooltipInfo.GetInventoryItem('player', slot)
  if not data or not data.lines then return nil end

  local enchantType = Enum.TooltipDataLineType and Enum.TooltipDataLineType.ItemEnchantmentPermanent or 15
  for _, line in ipairs(data.lines) do
    if line.type == enchantType and line.leftText then
      -- Strip Blizzard's "Enchanted: " prefix so the text stays compact
      return line.leftText:gsub('^Enchanted:%s*', '')
    end
  end
  return nil
end

-- Checks whether an equipped slot can hold an enchant (verifying Off Hand is a weapon)
local function CanSlotBeEnchanted(slot, link)
  if not link or not enchantableSlots[slot] then return false end
  if slot == 17 and type(C_Item) == 'table' and type(C_Item.GetItemInfoInstant) == 'function' then
    local _, _, _, _, _, classID = C_Item.GetItemInfoInstant(link)
    return classID == Enum.ItemClass.Weapon
  end
  return true
end

-- Scans gem sockets on an equipped item; returns formatted gem string and empty socket count
local function GetSlotGems(slot, link)
  if not link or type(C_TooltipInfo) ~= 'table' or type(C_TooltipInfo.GetInventoryItem) ~= 'function' then
    return nil, 0
  end
  local data = C_TooltipInfo.GetInventoryItem('player', slot)
  if not data or not data.lines then return nil, 0 end

  local socketType = Enum.TooltipDataLineType and Enum.TooltipDataLineType.GemSocket or 3
  local parts = {}
  local socketIndex = 0
local emptyCount = 0
for _, line in ipairs(data.lines) do
if line.type == socketType then
socketIndex = socketIndex + 1
local gemName = C_Item and C_Item.GetItemGem and C_Item.GetItemGem(link, socketIndex)
local gemID = C_Item and C_Item.GetItemGemID and C_Item.GetItemGemID(link, socketIndex)
local icon = gemID and C_Item.GetItemIconByID and C_Item.GetItemIconByID(gemID)
if gemName or icon then
local iconTag = icon and ('|T' .. icon .. ':12:12:0:0|t ') or ''
parts[#parts + 1] = iconTag .. '|cff66ccff' .. (gemName or 'Gemmed') .. '|r'
else
emptyCount = emptyCount + 1
parts[#parts + 1] = '|cffff4040Empty Socket|r'
end
end
end
return (#parts > 0 and table.concat(parts, '  ') or nil), emptyCount
end
-- Reads the item's upgrade track name (e.g., "Hero", "Myth", "Champion") without rank numbers
local function GetSlotUpgradeTrack(slot)
if type(C_TooltipInfo) ~= 'table' or type(C_TooltipInfo.GetInventoryItem) ~= 'function' then
return nil
end
local data = C_TooltipInfo.GetInventoryItem('player', slot)
if not data or not data.lines then return nil end
local upgradeType = Enum.TooltipDataLineType and Enum.TooltipDataLineType.ItemUpgradeLevel or 26
for _, line in ipairs(data.lines) do
if line.type == upgradeType and line.leftText then
-- Strips "Upgrade Level: " prefix and trailing " 6/6" fraction
local track = line.leftText:gsub('^.-:%s*', ''):gsub('%s*%d+/%d+$', '')
if track ~= '' then
return track
end
end
end
return nil
end
-- Performance tracking variables for Refresh() execution timing
local lastRefreshMs = 0
local maxRefreshMs = 0
local refreshCount = 0

-- ============================================================================
-- 6. UI REFRESH LOGIC
-- ============================================================================
-- Updates character header, 3D model, equipment slots, audit counters, and stat panels
local function Refresh()
local tStart = debugprofilestop()
if not panel then return end
-- Header: Name, Level, Race, Class, Spec, and Average Equipped iLvl
local name = UnitName('player') or 'Unknown'
local _, class = UnitClass('player')
local _, race = UnitRace('player')
local level = UnitLevel('player') or '?'
local specIndex = GetSpecialization()
local specName = specIndex and select(2, GetSpecializationInfo(specIndex)) or 'No specialization'
panel.title:SetText(name)
panel.subtitle:SetText(('Level %s  |  %s  |  %s  |  %s'):format(tostring(level), race or '', class or '', specName or ''))
local ilvl = type(GetAverageItemLevel) == 'function' and select(2, GetAverageItemLevel()) or 0
panel.ilvl:SetText(('Equipped iLvl: %.1f'):format(tonumber(ilvl) or 0))
if model and model.SetUnit then model:SetUnit('player') end
-- Equipment Slots: Icons, Links, Enchants, Gems, Color-Coded iLvl & Upgrade Track
local missingEnchants = 0
local emptySockets = 0
for _, entry in ipairs(panel.equipment) do
local texture = GetInventoryItemTexture('player', entry.slot)
entry.icon:SetTexture(texture or 'Interface\\Icons\\INV_Misc_QuestionMark')
entry.icon:SetDesaturated(not texture)
local link = GetInventoryItemLink('player', entry.slot)
-- Enchant check
local enchant = link and GetSlotEnchant(entry.slot)
local enchantLine = ''
if enchant then
enchantLine = '\n|cff1eff00' .. enchant .. '|r'
elseif CanSlotBeEnchanted(entry.slot, link) then
missingEnchants = missingEnchants + 1
enchantLine = '\n|cffff4040Missing Enchant|r'
end
-- Gem socket check
local gems, slotEmpty = nil, 0
if link then
gems, slotEmpty = GetSlotGems(entry.slot, link)
emptySockets = emptySockets + slotEmpty
end
-- Per-slot iLvl (color-coded vs equipped average) + upgrade track (excluding Shirt & Tabard)
local ilvlTag = ''
if link and entry.slot ~= 4 and entry.slot ~= 19 and type(C_Item) == 'table' and type(C_Item.GetDetailedItemLevelInfo) == 'function' then
local effectiveILvl = C_Item.GetDetailedItemLevelInfo(link)
if effectiveILvl and effectiveILvl > 0 then
local avg = tonumber(ilvl) or effectiveILvl
local diff = effectiveILvl - avg
local colorCode = '|cffffd100' -- Gold: within 4 ilvls of average
if diff >= 5 then
colorCode = '|cff1eff00'     -- Green: 5+ ilvls above average
elseif diff <= -5 then
colorCode = '|cffff4040'     -- Red: 5+ ilvls below average
end
local track = GetSlotUpgradeTrack(entry.slot)
local trackSuffix = track and (' - ' .. track) or ''
ilvlTag = '  ' .. colorCode .. '(' .. effectiveILvl .. trackSuffix .. ')|r'
end
end
local gemLine = gems and ('\n' .. gems) or ''
entry.label:SetText(entry.name .. ilvlTag .. (link and ('\n' .. link .. enchantLine .. gemLine) or '\nEmpty'))
end
-- Gear Audit Summary
if panel.auditText then
local enchantStatus = missingEnchants == 0
and '|cff1eff00Enchants: All Good|r'
or ('|cffff4040Missing Enchants: ' .. missingEnchants .. '|r')
local socketStatus = emptySockets == 0
and '|cff1eff00Sockets: All Filled|r'
or ('|cffff4040Empty Sockets: ' .. emptySockets .. '|r')
panel.auditText:SetText(enchantStatus .. '\n\n' .. socketStatus)
end
-- Primary Attributes & True Stat Values
if panel.attrText then
panel.attrText:SetText(GetAttributesText())
end
if panel.tsvText then
panel.tsvText:SetText(GetTrueStatsText())
end
-- Secondary Stats (sorted by custom/spec priority or Blizzard default order)
local stats = GetStats()
local sortEnabled = IsPrioritySortEnabled()
local order = sortEnabled and CurrentOrder() or blizzDefaultOrder
for i, row in ipairs(rows) do
local key = order[i] or statNames[i]
if sortEnabled then
row:SetText(('%d. %s  %.1f%%'):format(i, key, tonumber(stats[key]) or 0))
else
row:SetText(('%s  %.1f%%'):format(key, tonumber(stats[key]) or 0))
end
end
  if panel.sortToggle then
    panel.sortToggle:SetText(sortEnabled and 'Sort: Priority' or 'Sort: Default')
  end

  -- Stop timer, record last/peak refresh duration in ms, and increment run counter
  local elapsedMs = debugprofilestop() - tStart
  lastRefreshMs = elapsedMs
  if elapsedMs > maxRefreshMs then
    maxRefreshMs = elapsedMs
  end
  refreshCount = refreshCount + 1
end

-- ============================================================================
-- 7. FRAME CONSTRUCTION (STAT PRIORITY POPUP & MAIN CHARACTER SHEET)
-- ============================================================================
-- Builds the modal popup used to reorder per-spec stat priorities
local function BuildPriority()
priorityPanel = CreateFrame('Frame', nil, UIParent)
priorityPanel:SetSize(370, 320)
priorityPanel:SetPoint('CENTER')
priorityPanel:SetFrameStrata('DIALOG')
Backdrop(priorityPanel)
priorityPanel:Hide()
local title = Text(priorityPanel, 18, {.91, .76, .46})
title:SetPoint('TOP', 0, -18)
title:SetText('STAT PRIORITY')
local info = Text(priorityPanel, 11)
info:SetPoint('TOP', 0, -47)
info:SetText('Move a stat up or down; saved per specialization.')
priorityPanel.lines = {}
for i = 1, 4 do
local line = Text(priorityPanel, 13)
line:SetPoint('TOPLEFT', 36, -65 - (i * 42))
line:SetWidth(195)
line:SetJustifyH('LEFT')
local up = Button(priorityPanel, 'Up', 48, 25)
up:SetPoint('TOPRIGHT', -82, -60 - (i * 42))
local down = Button(priorityPanel, 'Down', 55, 25)
down:SetPoint('TOPRIGHT', -22, -60 - (i * 42))
up:SetScript('OnClick', function()
if i > 1 then
local order = CurrentOrder()
order[i], order[i - 1] = order[i - 1], order[i]
priorityPanel:Refresh()
Refresh()
end
end)
down:SetScript('OnClick', function()
if i < 4 then
local order = CurrentOrder()
order[i], order[i + 1] = order[i + 1], order[i]
priorityPanel:Refresh()
Refresh()
end
end)
priorityPanel.lines[i] = line
end
function priorityPanel:Refresh()
local order = CurrentOrder()
for i, line in ipairs(self.lines) do
line:SetText(i .. '. ' .. (order[i] or '?'))
end
end
local reset = Button(priorityPanel, 'Reset', 90, 27)
reset:SetPoint('BOTTOMLEFT', 25, 18)
reset:SetScript('OnClick', function()
local specIndex = GetSpecialization()
local specID = (specIndex and GetSpecializationInfo(specIndex)) or 0
ArmoryPrototypeDB.orders[specID] = DefaultOrder()
priorityPanel:Refresh()
Refresh()
end)
local close = Button(priorityPanel, 'Close', 90, 27)
close:SetPoint('BOTTOMRIGHT', -25, 18)
close:SetScript('OnClick', function() priorityPanel:Hide() end)
end
-- Builds the main ArmoryPrototype window, model viewer, gear slots, and stat columns
local function Build()
panel = CreateFrame('Frame', 'ArmoryPrototypeWindow', UIParent)
table.insert(UISpecialFrames, 'ArmoryPrototypeWindow')
panel:SetScript('OnHide', function()
if priorityPanel then priorityPanel:Hide() end
end)
panel:SetSize(1050, 645)
panel:SetFrameStrata('HIGH')
panel:SetClampedToScreen(true)
panel:SetMovable(true)
panel:EnableMouse(true)
panel:RegisterForDrag('LeftButton')
-- Restore saved window position or place in default upper-left spot
if ArmoryPrototypeDB and ArmoryPrototypeDB.windowPos then
local p, rp, x, y = unpack(ArmoryPrototypeDB.windowPos)
panel:SetPoint(p, UIParent, rp, x, y)
else
panel:SetPoint('TOPLEFT', UIParent, 'TOPLEFT', 20, -100)
end
panel:SetUserPlaced(false)
panel:SetScript('OnDragStart', panel.StartMoving)
panel:SetScript('OnDragStop', function(self)
self:StopMovingOrSizing()
local p, _, rp, x, y = self:GetPoint()
ArmoryPrototypeDB = ArmoryPrototypeDB or {}
ArmoryPrototypeDB.windowPos = { p, rp, x, y }
end)
Backdrop(panel)
-- Top Header: Character Title, Subtitle, Equipped iLvl, iLvl Color Legend, and Close Button
panel.title = Text(panel, 23, {.94, .78, .47})
panel.title:SetPoint('TOPLEFT', 28, -20)
panel.subtitle = Text(panel, 11)
panel.subtitle:SetPoint('TOPLEFT', 28, -56)
panel.ilvl = Text(panel, 13, {.94, .78, .47})
panel.ilvl:SetPoint('TOPRIGHT', -55, -28)
local ilvlLegend = Text(panel, 10, {0.75, 0.75, 0.75})
ilvlLegend:SetPoint('TOPRIGHT', panel.ilvl, 'BOTTOMRIGHT', 0, -4)
ilvlLegend:SetText('iLvl vs Avg:  |cff1eff00+5 Upgrade|r   |cffffd100±4 Avg|r   |cffff4040-5 Low|r')
local close = Button(panel, 'X', 30, 25)
close:SetPoint('TOPRIGHT', -12, -12)
close:SetScript('OnClick', function() panel:Hide() end)
-- Center 3D Player Model & Rotation Controls
model = CreateFrame('PlayerModel', nil, panel)
model:SetSize(300, 420)
model:SetPoint('CENTER', -150, -15)
if model.SetUnit then model:SetUnit('player') end
local turnL = Button(panel, '<', 30, 25)
turnL:SetPoint('BOTTOM', model, 'BOTTOM', -25, -5)
local turnR = Button(panel, '>', 30, 25)
turnR:SetPoint('BOTTOM', model, 'BOTTOM', 25, -5)
local angle = 0
turnL:SetScript('OnClick', function() angle = angle - .25; if model.SetFacing then model:SetFacing(angle) end end)
turnR:SetScript('OnClick', function() angle = angle + .25; if model.SetFacing then model:SetFacing(angle) end end)
-- Left & Right Armor/Accessory Equipment Columns
panel.equipment = {}
for _, item in ipairs(slots) do
local side, name, slot = unpack(item)
local index = side == 1 and #panel.equipment + 1 or #panel.equipment - 7
local x = side == 1 and 24 or 525
local y = -105 - (index - 1) * 55
local icon = panel:CreateTexture(nil, 'ARTWORK')
icon:SetSize(35, 35)
icon:SetPoint('TOPLEFT', x, y)
local label = Text(panel, 10)
label:SetWidth(160)
label:SetJustifyH('LEFT')
label:SetPoint('LEFT', icon, 'RIGHT', 6, 0)
local hit = CreateFrame('Button', nil, panel)
hit:SetAllPoints(icon)
hit:SetScript('OnEnter', function(self)
GameTooltip:SetOwner(self, 'ANCHOR_RIGHT')
GameTooltip:SetInventoryItem('player', slot)
GameTooltip:Show()
end)
hit:SetScript('OnLeave', function() GameTooltip:Hide() end)
panel.equipment[#panel.equipment + 1] = {icon = icon, label = label, name = name, slot = slot}
end
-- Bottom Weapon Slots (Main Hand & Off Hand)
for i, item in ipairs({{'Main Hand', 16}, {'Off Hand', 17}}) do
local x = 230 + (i - 1) * 240
local icon = panel:CreateTexture(nil, 'ARTWORK')
icon:SetSize(30, 30)
icon:SetPoint('BOTTOMLEFT', x, 28)
local label = Text(panel, 10)
label:SetWidth(190)
label:SetJustifyH('LEFT')
label:SetPoint('LEFT', icon, 'RIGHT', 6, 0)
local slot = item[2]
local hit = CreateFrame('Button', nil, panel)
hit:SetAllPoints(icon)
hit:SetScript('OnEnter', function(self)
GameTooltip:SetOwner(self, 'ANCHOR_RIGHT')
GameTooltip:SetInventoryItem('player', slot)
GameTooltip:Show()
end)
hit:SetScript('OnLeave', function() GameTooltip:Hide() end)
panel.equipment[#panel.equipment + 1] = {icon = icon, label = label, name = item[1], slot = slot}
end
-- Right Column Section 1: ATTRIBUTES (Health, Mana/Power, Primary Stat, Stamina)
local attrTitle = Text(panel, 17, {.94, .78, .47})
attrTitle:SetPoint('TOPLEFT', 770, -110)
attrTitle:SetText('ATTRIBUTES')
panel.attrText = Text(panel, 11)
panel.attrText:SetPoint('TOPLEFT', 775, -142)
panel.attrText:SetWidth(255)
panel.attrText:SetJustifyH('LEFT')
-- Right Column Section 2: SECONDARY STATS & Priority Controls
local statsTitle = Text(panel, 17, {.94, .78, .47})
statsTitle:SetPoint('TOPLEFT', 770, -195)
statsTitle:SetText('SECONDARY STATS')
for i = 1, 4 do
local row = Text(panel, 12)
row:SetPoint('TOPLEFT', 775, -228 - (i - 1) * 22)
rows[i] = row
end
local edit = Button(panel, 'Edit Priority', 120, 29)
edit:SetPoint('TOPLEFT', 775, -322)
edit:SetScript('OnClick', function() priorityPanel:Refresh(); priorityPanel:Show() end)
local sortToggle = Button(panel, 'Sort: Priority', 115, 29)
sortToggle:SetPoint('LEFT', edit, 'RIGHT', 8, 0)
sortToggle:SetScript('OnClick', function()
ArmoryPrototypeDB.sortByPriority = not IsPrioritySortEnabled()
Refresh()
end)
panel.sortToggle = sortToggle
-- Right Column Section 3: GEAR AUDIT (Missing Enchants & Empty Sockets)
local auditTitle = Text(panel, 17, {.94, .78, .47})
auditTitle:SetPoint('TOPLEFT', 770, -372)
auditTitle:SetText('GEAR AUDIT')
panel.auditText = Text(panel, 12)
panel.auditText:SetPoint('TOPLEFT', 775, -404)
panel.auditText:SetWidth(240)
panel.auditText:SetJustifyH('LEFT')
-- Right Column Section 4: TRUE STAT VALUES (Diminishing Returns Breakdown)
local tsvTitle = Text(panel, 17, {.94, .78, .47})
tsvTitle:SetPoint('TOPLEFT', 770, -462)
tsvTitle:SetText('TRUE STAT VALUES')
panel.tsvText = Text(panel, 11)
panel.tsvText:SetPoint('TOPLEFT', 775, -494)
panel.tsvText:SetWidth(240)
panel.tsvText:SetJustifyH('LEFT')
BuildPriority()
panel:Hide()
Refresh()
end
-- ============================================================================
-- 7B. PERFORMANCE & RESOURCE MONITOR (/armoryperf)
-- ============================================================================

local perfPanel

local function BuildPerfMonitor()
  perfPanel = CreateFrame('Frame', 'ArmoryPrototypePerfWindow', UIParent)
  table.insert(UISpecialFrames, 'ArmoryPrototypePerfWindow')
  perfPanel:SetSize(290, 175)
  perfPanel:SetPoint('TOPRIGHT', UIParent, 'TOPRIGHT', -40, -240)
  perfPanel:SetFrameStrata('DIALOG')
  perfPanel:SetClampedToScreen(true)
  perfPanel:SetMovable(true)
  perfPanel:EnableMouse(true)
  perfPanel:RegisterForDrag('LeftButton')
  perfPanel:SetScript('OnDragStart', perfPanel.StartMoving)
  perfPanel:SetScript('OnDragStop', perfPanel.StopMovingOrSizing)
  Backdrop(perfPanel)
  perfPanel:Hide()

  local title = Text(perfPanel, 15, {.94, .78, .47})
  title:SetPoint('TOPLEFT', 14, -12)
  title:SetText('ADDON RESOURCE MONITOR')

  local close = Button(perfPanel, 'X', 24, 22)
  close:SetPoint('TOPRIGHT', -8, -8)
  close:SetScript('OnClick', function() perfPanel:Hide() end)

  local body = Text(perfPanel, 11)
  body:SetPoint('TOPLEFT', 14, -42)
  body:SetWidth(262)
  body:SetJustifyH('LEFT')

  local cpuBtn = Button(perfPanel, 'Toggle CPU Profiling', 150, 24)
  cpuBtn:SetPoint('BOTTOMLEFT', 14, 12)
  cpuBtn:SetScript('OnClick', function()
    local enabled = GetCVarBool('scriptProfile')
    SetCVar('scriptProfile', enabled and '0' or '1')
    ReloadUI()
  end)

  local gcBtn = Button(perfPanel, 'Run GC', 95, 24)
  gcBtn:SetPoint('BOTTOMRIGHT', -14, 12)
  gcBtn:SetScript('OnClick', function()
    collectgarbage('collect')
  end)

  -- Refresh stats once every 1.0 second while the window is open
  local elapsedTotal = 0
  perfPanel:SetScript('OnUpdate', function(_, elapsed)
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
         lastRefreshMs,
         lastRefreshMs * 1000,
         maxRefreshMs,
         refreshCount,
         fps
       )
    )

    cpuBtn:SetText(cpuEnabled and 'Disable CPU (Reload)' or 'Enable CPU (Reload)')
  end)
end
-- ============================================================================
-- 7C. MINIMAP BUTTON & SLASH COMMAND SHORTCUT MENU
-- ============================================================================

local minimapBtn

-- Positions the button along the circular border of the Minimap using a saved angle (in degrees)
local function UpdateMinimapButtonPosition()
  if not minimapBtn or not Minimap then return end
  local angleDeg = (ArmoryPrototypeDB and ArmoryPrototypeDB.minimapAngle) or 220
  local rad = math.rad(angleDeg)
  local radius = (Minimap:GetWidth() / 2) + 8
  local x = math.cos(rad) * radius
  local y = math.sin(rad) * radius
  minimapBtn:ClearAllPoints()
  minimapBtn:SetPoint('CENTER', Minimap, 'CENTER', x, y)
end

-- Opens a clean Blizzard context menu with all slash-command actions
local function OpenCommandMenu(owner)
  if type(MenuUtil) == 'table' and type(MenuUtil.CreateContextMenu) == 'function' then
    MenuUtil.CreateContextMenu(owner, function(_, rootDescription)
      rootDescription:CreateTitle('Armory Prototype')

      rootDescription:CreateButton('Toggle Character Sheet (/armorytest)', function()
        SlashCmdList.ARMORYPROTOTYPE()
      end)

      rootDescription:CreateButton('Resource Monitor (/armoryperf)', function()
        SlashCmdList.ARMORYPERF()
      end)

      rootDescription:CreateButton('Reset Window Position (/armoryresetpos)', function()
        SlashCmdList.ARMORYRESETPOS()
      end)

      rootDescription:CreateDivider()

      rootDescription:CreateButton('Reload UI (/rl)', function()
        ReloadUI()
      end)
    end)
  else
    -- Fallback if MenuUtil is ever unavailable: toggle character sheet
    SlashCmdList.ARMORYPROTOTYPE()
  end
end

-- Builds the draggable circular Minimap button
local function BuildMinimapButton()
  if minimapBtn or not Minimap then return end

  minimapBtn = CreateFrame('Button', 'ArmoryPrototypeMinimapButton', Minimap)
  minimapBtn:SetSize(31, 31)
  minimapBtn:SetFrameStrata('MEDIUM')
  minimapBtn:SetFrameLevel(8)
  minimapBtn:RegisterForClicks('LeftButtonUp', 'RightButtonUp')
  minimapBtn:RegisterForDrag('LeftButton')
  minimapBtn:SetHighlightTexture('Interface\\Minimap\\UI-Minimap-ZoomButton-Highlight')

  -- Standard circular minimap border ring
  local overlay = minimapBtn:CreateTexture(nil, 'OVERLAY')
  overlay:SetSize(53, 53)
  overlay:SetTexture('Interface\\Minimap\\MiniMap-TrackingBorder')
  overlay:SetPoint('TOPLEFT')

  -- Circular icon art inside the ring
  local icon = minimapBtn:CreateTexture(nil, 'BACKGROUND')
  icon:SetSize(20, 20)
  icon:SetTexture('Interface\\AddOns\\ArmoryPrototype\\Icon')
  icon:SetPoint('CENTER', 0, 1)
  if icon.AddMaskTexture then
    local mask = minimapBtn:CreateMaskTexture()
    mask:SetTexture('Interface\\CharacterFrame\\TempPortraitAlphaMask', 'CLAMPTOBLACKADDITIVE', 'CLAMPTOBLACKADDITIVE')
    mask:SetAllPoints(icon)
    icon:AddMaskTexture(mask)
  end

  -- Drag around the Minimap rim and save angle
  minimapBtn:SetScript('OnDragStart', function(self)
    self:SetScript('OnUpdate', function()
      local mx, my = Minimap:GetCenter()
      local cx, cy = GetCursorPosition()
      local scale = Minimap:GetEffectiveScale()
      cx, cy = cx / scale, cy / scale
      local angleDeg = math.deg(math.atan2(cy - my, cx - mx))
      ArmoryPrototypeDB = ArmoryPrototypeDB or {}
      ArmoryPrototypeDB.minimapAngle = angleDeg
      UpdateMinimapButtonPosition()
    end)
  end)

  minimapBtn:SetScript('OnDragStop', function(self)
    self:SetScript('OnUpdate', nil)
  end)

  -- Click to open the command menu (or Left-Click sheet / Right-Click menu if preferred)
  minimapBtn:SetScript('OnClick', function(self, button)
    OpenCommandMenu(self)
  end)

  minimapBtn:SetScript('OnEnter', function(self)
    GameTooltip:SetOwner(self, 'ANCHOR_LEFT')
    GameTooltip:AddLine('Armory Prototype', 0.94, 0.78, 0.47)
    GameTooltip:AddLine('Click: Open shortcut menu', 0.9, 0.9, 0.9)
    GameTooltip:AddLine('Drag: Move around minimap', 0.7, 0.7, 0.7)
    GameTooltip:Show()
  end)

  minimapBtn:SetScript('OnLeave', function()
    GameTooltip:Hide()
  end)

  UpdateMinimapButtonPosition()
end
-- ============================================================================
-- 8. BLIZZARD HOTKEY HOOK, EVENTS & SLASH COMMANDS
-- ============================================================================
-- Post-hooks ToggleCharacter("PaperDollFrame") so pressing C opens this sheet without tainting Blizzard frames
local function InstallCharacterHotkeyHook()
if type(ToggleCharacter) ~= 'function' then
print('|cffffaa00Armory Prototype: character hotkey hook unavailable; use /armorytest.|r')
return
end
hooksecurefunc('ToggleCharacter', function(frameName)
if frameName ~= 'PaperDollFrame' or not panel then return end
if CharacterFrame and CharacterFrame:IsShown() and not InCombatLockdown() then
CharacterFrame:Hide()
end
if panel:IsShown() then
panel:Hide()
if priorityPanel then priorityPanel:Hide() end
else
Refresh()
panel:Show()
end
end)
end
-- Register game events to initialize on login and auto-refresh on gear/spec/stat changes
A:RegisterEvent('PLAYER_LOGIN')
A:RegisterEvent('PLAYER_EQUIPMENT_CHANGED')
A:RegisterEvent('PLAYER_SPECIALIZATION_CHANGED')
A:RegisterEvent('COMBAT_RATING_UPDATE')
A:RegisterEvent('UNIT_STATS')
A:RegisterEvent('UNIT_MAXHEALTH')
A:SetScript('OnEvent', function(_, event)
if event == 'PLAYER_LOGIN' then
    ArmoryPrototypeDB = ArmoryPrototypeDB or {}
    Build()
    BuildMinimapButton()
    InstallCharacterHotkeyHook()
    print('|cffd6ae66Armory Prototype|r loaded. Press your Character key (usually C), or use /armorytest.')
  elseif panel and panel:IsShown() then
    Refresh()
  end
end)
-- /armorytest: Toggles the character sheet
SLASH_ARMORYPROTOTYPE1 = '/armorytest'
SlashCmdList.ARMORYPROTOTYPE = function()
if not panel then print('Armory Prototype is not initialized yet.'); return end
if panel:IsShown() then
panel:Hide()
if priorityPanel then priorityPanel:Hide() end
else
Refresh()
panel:Show()
end
end
-- /armoryresetpos: Resets the saved window coordinates back to default upper-left
SLASH_ARMORYRESETPOS1 = '/armoryresetpos'
SlashCmdList.ARMORYRESETPOS = function()
if ArmoryPrototypeDB then ArmoryPrototypeDB.windowPos = nil end
if panel then
panel:ClearAllPoints()
panel:SetPoint('TOPLEFT', UIParent, 'TOPLEFT', 20, -100)
end
print('|cffd6ae66Armory Prototype|r window position reset to default.')
end
-- /rl: Quick UI reload shortcut
SLASH_ARMORYRELOAD1 = '/rl'
SlashCmdList.ARMORYRELOAD = function()
ReloadUI()
end
-- /armoryperf: Toggles the addon memory/CPU resource monitor
SLASH_ARMORYPERF1 = '/armoryperf'
SlashCmdList.ARMORYPERF = function()
  if not perfPanel then BuildPerfMonitor() end
  if perfPanel:IsShown() then
    perfPanel:Hide()
  else
    perfPanel:Show()
  end
end
