-- Extracted from original working source.
local addonName, ns = ...

-- ============================================================================
-- 5. EQUIPMENT TOOLTIP SCANNERS (ENCHANTS, GEMS, UPGRADE TRACKS)
-- ============================================================================

-- Reads permanent enchant text from an equipped item's tooltip
function ns.GetSlotEnchant(slot)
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
function ns.CanSlotBeEnchanted(slot, link)
  if not link or not ns.enchantableSlots[slot] then return false end
  if slot == 17 and type(C_Item) == 'table' and type(C_Item.GetItemInfoInstant) == 'function' then
    local _, _, _, _, _, classID = C_Item.GetItemInfoInstant(link)
    return classID == Enum.ItemClass.Weapon
  end
  return true
end

-- Scans gem sockets on an equipped item; returns formatted gem string and empty socket count
function ns.GetSlotGems(slot, link)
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
function ns.GetSlotUpgradeTrack(slot)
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
ns.lastRefreshMs = 0
ns.maxRefreshMs = 0
ns.refreshCount = 0

