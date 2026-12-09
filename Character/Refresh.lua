-- Extracted from original working source.
local addonName, ns = ...
-- ============================================================
-- PERFORMANCE LOGGING
-- Limit refresh log entries to one every 5 seconds.
-- ============================================================

local lastPerformanceLog = 0
local PERFORMANCE_LOG_INTERVAL = 5
-- Midnight can return restricted values from game APIs.
-- Check before arithmetic, comparisons, concatenation or formatting.
local function SafeNumber(v)
  if type(issecretvalue) == 'function' and issecretvalue(v) then return nil end
  if type(v) ~= 'number' or v ~= v then return nil end
  return v
end
local function SafeText(v)
  if type(issecretvalue) == 'function' and issecretvalue(v) then return nil end
  if type(v) == 'string' then return v end
  return nil
end
local function SafeValue(v)
  if type(issecretvalue) == 'function' and issecretvalue(v) then return nil end
  return v
end


-- ============================================================================
-- 6. UI REFRESH LOGIC
-- ============================================================================
-- Updates character header, 3D model, equipment slots, audit counters, and stat panels
function ns.Refresh()
local tStart = debugprofilestop()
if not ns.panel then return end
-- ============================================================
-- MODULE PROFILER: START
-- Only records timing when module profiling is enabled.
-- ============================================================
local profilerStart = ns.ModuleProfiler
    and ns.ModuleProfiler:Start()
-- MODULE PROFILER: Header
local headerStart = ns.ModuleProfiler and ns.ModuleProfiler:Start()
-- Header: Name, Level, Race, Class, Spec, and Average Equipped iLvl
local name = SafeText(UnitName('player')) or 'Unknown'
local _, class = UnitClass('player')
class = SafeText(class)
local _, race = UnitRace('player')
race = SafeText(race)
local level = SafeNumber(UnitLevel('player')) or '?'
local specIndex = SafeNumber(GetSpecialization())
local specName = specIndex and SafeText(select(2, GetSpecializationInfo(specIndex))) or 'No specialization'
ns.panel.title:SetText(name)
ns.panel.subtitle:SetText(('Level %s  |  %s  |  %s  |  %s'):format(tostring(level), race or '', class or '', specName or ''))
local ilvl = type(GetAverageItemLevel) == 'function' and SafeNumber(select(2, GetAverageItemLevel())) or nil
ns.panel.ilvl:SetText(ilvl and ('Equipped iLvl: %.1f'):format(ilvl) or 'Equipped iLvl: Unavailable')
if ns.model and ns.model.SetUnit then ns.model:SetUnit('player') end
if ns.ModuleProfiler then
    ns.ModuleProfiler:Stop('Character.Header', headerStart)
end
-- Equipment Slots: Icons, Links, Enchants, Gems, Color-Coded iLvl & Upgrade Track
-- MODULE PROFILER: Equipment
local equipmentStart = ns.ModuleProfiler and ns.ModuleProfiler:Start()
local missingEnchants = 0
local emptySockets = 0
local socketDataUnverified = false
for _, entry in ipairs(ns.panel.equipment) do
local texture = SafeValue(GetInventoryItemTexture('player', entry.slot))
entry.icon:SetTexture(texture or 'Interface\\Icons\\INV_Misc_QuestionMark')
entry.icon:SetDesaturated(not texture)
local link = SafeText(GetInventoryItemLink('player', entry.slot))
-- Enchant check
local enchant = link and SafeText(ns.GetSlotEnchant(entry.slot))
local enchantLine = ''
if enchant then
enchantLine = '\n|cff1eff00' .. enchant .. '|r'
elseif ns.CanSlotBeEnchanted(entry.slot, link) then
missingEnchants = missingEnchants + 1
enchantLine = '\n|cffff4040Missing Enchant|r'
end
-- Gem socket check
local gems, slotEmpty = nil, 0
if link then
gems, slotEmpty = ns.GetSlotGems(entry.slot, link)
gems = SafeText(gems)
if SafeNumber(slotEmpty) == nil then socketDataUnverified = true end
emptySockets = emptySockets + (SafeNumber(slotEmpty) or 0)
end
-- Per-slot iLvl (color-coded vs equipped average) + upgrade track (excluding Shirt & Tabard)
local ilvlTag = ''
if link and entry.slot ~= 4 and entry.slot ~= 19 and type(C_Item) == 'table' and type(C_Item.GetDetailedItemLevelInfo) == 'function' then
local effectiveILvl = SafeNumber(C_Item.GetDetailedItemLevelInfo(link))
if effectiveILvl and effectiveILvl > 0 then
local avg = ilvl or effectiveILvl
local diff = effectiveILvl - avg
local colorCode = '|cffffd100' -- Gold: within 4 ilvls of average
if diff >= 5 then
colorCode = '|cff1eff00'     -- Green: 5+ ilvls above average
elseif diff <= -5 then
colorCode = '|cffff4040'     -- Red: 5+ ilvls below average
end
local track = SafeText(ns.GetSlotUpgradeTrack(entry.slot))
local trackSuffix = track and (' - ' .. track) or ''
ilvlTag = '  ' .. colorCode .. '(' .. effectiveILvl .. trackSuffix .. ')|r'
end
end
local gemLine = gems and ('\n' .. gems) or ''
entry.label:SetText(entry.name .. ilvlTag .. (link and ('\n' .. link .. enchantLine .. gemLine) or '\nEmpty'))
end
if ns.ModuleProfiler then
    ns.ModuleProfiler:Stop('Character.Equipment', equipmentStart)
end
-- MODULE PROFILER: Audit
local auditStart = ns.ModuleProfiler and ns.ModuleProfiler:Start()
-- Gear Audit Summary
if ns.panel.auditText then
local enchantStatus = missingEnchants == 0
and '|cff1eff00Enchants: No missing enchants confirmed|r'
or ('|cffff4040Missing Enchants: ' .. missingEnchants .. '|r')
local socketStatus = socketDataUnverified
and '|cffffd100Sockets: Unable to Verify|r'
or (emptySockets == 0
  and '|cff1eff00Sockets: No confirmed empty sockets|r'
  or ('|cffff4040Empty Sockets: ' .. emptySockets .. '|r'))
ns.panel.auditText:SetText(enchantStatus .. '\n\n' .. socketStatus)
end
if ns.ModuleProfiler then
    ns.ModuleProfiler:Stop('Character.GearAudit', auditStart)
end
-- MODULE PROFILER: Attributes
local attributesStart = ns.ModuleProfiler and ns.ModuleProfiler:Start()
-- Primary Attributes & True Stat Values
if ns.panel.attrText then
ns.panel.attrText:SetText(SafeText(ns.GetAttributesText()) or 'Attributes temporarily unavailable')
end
if ns.panel.tsvText then
ns.panel.tsvText:SetText(SafeText(ns.GetTrueStatsText()) or 'True Stat Values temporarily unavailable')
end
if ns.ModuleProfiler then
    ns.ModuleProfiler:Stop('Character.Attributes', attributesStart)
end
-- MODULE PROFILER: Stats
local statsStart = ns.ModuleProfiler and ns.ModuleProfiler:Start()
-- Secondary Stats (sorted by custom/spec priority or Blizzard default order)
local stats = ns.GetStats() or {}
-- ============================================================
-- STAT PRIORITY MODE
-- Recommended uses specialization presets.
-- Custom uses the saved per-specialization order.
-- ============================================================

-- Default to Recommended if saved settings are unavailable.
local priorityMode =
    (ArmoryPrototypeDB and ArmoryPrototypeDB.priorityMode)
    or 'recommended'

local order = priorityMode == 'custom'
    and ns.CurrentOrder()
    or ns.DefaultOrder()
-- Display stats in the selected priority order.
for i, row in ipairs(ns.rows) do
    local key = order[i] or ns.statNames[i]

    local value = SafeNumber(stats[key])
    local data = ns.GetStatBarData and ns.GetStatBarData(key, value)
    if data and (SafeNumber(data.rating) == nil or SafeNumber(data.progress) == nil) then data = nil end
    local setting = ArmoryPrototypeDB and ArmoryPrototypeDB.statBars or {}
    local style = setting.style or 'bars'
    local pctText = (type(value) == 'number') and ('%.1f%%'):format(value) or '--'
    local ratingText = data and ('  (%d)'):format(data.rating) or ''
    row:SetText(('%d. %s  %s%s'):format(i, key, pctText,
      setting.showRating == false and '' or ratingText))
    local visual = ns.panel.statBars and ns.panel.statBars[i]
    if visual then
      local show = style ~= 'numbers'
      visual.bar:SetShown(show)
      visual.marker:SetShown(show and setting.showMarkers ~= false)
      if show then
        visual.bar:SetValue(data and data.progress or 0)
        local mode = setting.colorMode or 'class'
        local r,g,b = .86,.67,.32
        if mode == 'class' then
          local _,class = UnitClass('player')
          local c = class and RAID_CLASS_COLORS and RAID_CLASS_COLORS[class]
          if c then r,g,b=c.r,c.g,c.b end
        elseif mode == 'theme' and ns.GetAccentColor then
          r,g,b = ns.GetAccentColor()
        elseif mode == 'custom' then
          local c = setting.customColor or {.4,.7,1}
          r,g,b=c[1],c[2],c[3]
        elseif mode == 'proximity' then
          local p = data and data.progress or 0
          if p >= .9 then r,g,b=1,.22,.18
          elseif p >= .7 then r,g,b=1,.57,.12
          else r,g,b=.25,.78,.4 end
        end
        visual.bar:SetStatusBarColor(r,g,b)
        visual.bar:SetScript('OnEnter',function(self)
          if setting.tooltips == false then return end
          GameTooltip:SetOwner(self,'ANCHOR_RIGHT')
          GameTooltip:AddLine(key)
          if data then
            GameTooltip:AddLine(('Rating: %d | Estimated DR loss: %d'):format(data.rating,data.lost),1,1,1)
            GameTooltip:AddLine(data.nextLimit and
              ('Estimated %.1f%% toward next raw DR threshold (%.0f%%)'):format(data.progress*100,data.nextLimit)
              or 'Above configured DR brackets',.9,.8,.55)
            GameTooltip:AddLine('DR progress is an estimate; validate against game data.',.7,.7,.7)
          else GameTooltip:AddLine('Rating data unavailable',.8,.8,.8) end
          GameTooltip:Show()
        end)
        visual.bar:SetScript('OnLeave',function() GameTooltip:Hide() end)
      end
    end
end

-- Synchronize the character-sheet priority toggle.
if ns.panel.priorityToggle then
    ns.panel.priorityToggle:SetText(
        priorityMode == 'custom'
        and 'Priority: Custom'
        or 'Priority: Recommended'
    )
end

if ns.ModuleProfiler then
    ns.ModuleProfiler:Stop('Character.Stats', statsStart)
end
  -- Stop timer, record last/peak refresh duration in ms, and increment run counter
  local elapsedMs = debugprofilestop() - tStart
  ns.lastRefreshMs = elapsedMs
  if elapsedMs > ns.maxRefreshMs then
    ns.maxRefreshMs = elapsedMs
  end
  ns.refreshCount = ns.refreshCount + 1
    -- ============================================================
-- MODULE PROFILER: STOP
-- Record the completed character-sheet refresh duration.
-- ============================================================

if ns.ModuleProfiler then
    ns.ModuleProfiler:Stop('Character.Refresh', profilerStart)
end
    -- ============================================================
-- DEBUG LOG: CHARACTER REFRESH PERFORMANCE
-- Uses the existing refresh timer.
-- Throttled to avoid excessive logging and memory allocations.
-- ============================================================

if ns.DebugLog and ns.DebugLog:IsEnabled() then

    local now = GetTime()

    if now - lastPerformanceLog >= PERFORMANCE_LOG_INTERVAL then

        ns.DebugLog:Performance(
            'Character.Refresh',
            ('Refresh completed in %.3f ms'):format(elapsedMs)
        )

        lastPerformanceLog = now

    end

end
end

