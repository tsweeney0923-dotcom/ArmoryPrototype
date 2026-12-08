-- Extracted from original working source.
local addonName, ns = ...

local addonName, ns = ...
ns.A = CreateFrame('Frame')
ns.panel, ns.priorityPanel, ns.model = nil, nil, nil
-- ============================================================================
-- 1. CONSTANTS & SLOT DEFINITIONS
-- ============================================================================

-- Equipment column layout: { columnIndex (1=Left, 2=Right), displayName, inventorySlotID }
ns.slots = {
  {1, 'Head', 1},     {1, 'Neck', 2},      {1, 'Shoulders', 3}, {1, 'Back', 15},
  {1, 'Chest', 5},    {1, 'Shirt', 4},     {1, 'Tabard', 19},   {1, 'Wrists', 9},
  {2, 'Hands', 10},   {2, 'Waist', 6},     {2, 'Legs', 7},      {2, 'Feet', 8},
  {2, 'Finger 1', 11},{2, 'Finger 2', 12}, {2, 'Trinket 1', 13},{2, 'Trinket 2', 14},
}

-- Slots eligible for permanent enchantments in Midnight (slot 17 checked for weapon class)
ns.enchantableSlots = {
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
ns.statNames = {'Haste', 'Mastery', 'Critical Strike', 'Versatility'}
ns.rows = {}

-- Maps Blizzard's specialization primaryStat index to display labels
ns.primaryStatLabels = {
  [1] = 'Strength',
  [2] = 'Agility',
  [4] = 'Intellect',
}

-- Diminishing returns brackets for secondary stat combat ratings
ns.drBrackets = {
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
function ns.Text(parent, size, color)
  local f = parent:CreateFontString(nil, 'OVERLAY', 'GameFontNormal')
  f:SetFont(STANDARD_TEXT_FONT, size, 'OUTLINE')
  f:SetTextColor(unpack(color or {0.92, 0.90, 0.82}))
  return f
end

-- Creates a standard UI panel button
function ns.Button(parent, label, w, h)
  local b = CreateFrame('Button', nil, parent, 'UIPanelButtonTemplate')
  b:SetSize(w, h)
  b:SetText(label)
  return b
end

-- Applies the dark background texture and gold top accent border to a frame
function ns.Backdrop(f)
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

ns.blizzDefaultOrder = ns.blizzDefaultOrder or {'Critical Strike', 'Haste', 'Mastery', 'Versatility'}

-- Returns the default stat priority preset for the player's current specID (from SpecPresets.lua)
function ns.DefaultOrder()
  local specIndex = GetSpecialization()
  local specID = specIndex and GetSpecializationInfo(specIndex)
  local preset = (specID and ns.specPresets and ns.specPresets[specID]) or ns.blizzDefaultOrder
  return {preset[1], preset[2], preset[3], preset[4]}
end

-- Returns whether secondary stats should sort by priority (true) or Blizzard default order (false)
function ns.IsPrioritySortEnabled()
  ArmoryPrototypeDB = ArmoryPrototypeDB or {}
  if ArmoryPrototypeDB.sortByPriority == nil then
    ArmoryPrototypeDB.sortByPriority = true
  end
  return ArmoryPrototypeDB.sortByPriority
end

-- Retrieves (or initializes) the saved stat priority list for the player's active specID
function ns.CurrentOrder()
  ArmoryPrototypeDB = ArmoryPrototypeDB or {}
  local specIndex = GetSpecialization()
  local specID = (specIndex and GetSpecializationInfo(specIndex)) or 0
  ArmoryPrototypeDB.orders = ArmoryPrototypeDB.orders or {}
  ArmoryPrototypeDB.orders[specID] = ArmoryPrototypeDB.orders[specID] or ns.DefaultOrder()
  return ArmoryPrototypeDB.orders[specID]
end
