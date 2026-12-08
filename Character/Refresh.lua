-- Extracted from original working source.
local addonName, ns = ...
-- ============================================================
-- PERFORMANCE LOGGING
-- Limit refresh log entries to one every 5 seconds.
-- ============================================================

local lastPerformanceLog = 0
local PERFORMANCE_LOG_INTERVAL = 5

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
local name = UnitName('player') or 'Unknown'
local _, class = UnitClass('player')
local _, race = UnitRace('player')
local level = UnitLevel('player') or '?'
local specIndex = GetSpecialization()
local specName = specIndex and select(2, GetSpecializationInfo(specIndex)) or 'No specialization'
ns.panel.title:SetText(name)
ns.panel.subtitle:SetText(('Level %s  |  %s  |  %s  |  %s'):format(tostring(level), race or '', class or '', specName or ''))
local ilvl = type(GetAverageItemLevel) == 'function' and select(2, GetAverageItemLevel()) or 0
ns.panel.ilvl:SetText(('Equipped iLvl: %.1f'):format(tonumber(ilvl) or 0))
if ns.model and ns.model.SetUnit then ns.model:SetUnit('player') end
if ns.ModuleProfiler then
    ns.ModuleProfiler:Stop('Character.Header', headerStart)
end
-- Equipment Slots: Icons, Links, Enchants, Gems, Color-Coded iLvl & Upgrade Track
-- MODULE PROFILER: Equipment
local equipmentStart = ns.ModuleProfiler and ns.ModuleProfiler:Start()
local missingEnchants = 0
local emptySockets = 0
for _, entry in ipairs(ns.panel.equipment) do
local texture = GetInventoryItemTexture('player', entry.slot)
entry.icon:SetTexture(texture or 'Interface\\Icons\\INV_Misc_QuestionMark')
entry.icon:SetDesaturated(not texture)
local link = GetInventoryItemLink('player', entry.slot)
-- Enchant check
local enchant = link and ns.GetSlotEnchant(entry.slot)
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
local track = ns.GetSlotUpgradeTrack(entry.slot)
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
and '|cff1eff00Enchants: All Good|r'
or ('|cffff4040Missing Enchants: ' .. missingEnchants .. '|r')
local socketStatus = emptySockets == 0
and '|cff1eff00Sockets: All Filled|r'
or ('|cffff4040Empty Sockets: ' .. emptySockets .. '|r')
ns.panel.auditText:SetText(enchantStatus .. '\n\n' .. socketStatus)
end
if ns.ModuleProfiler then
    ns.ModuleProfiler:Stop('Character.GearAudit', auditStart)
end
-- MODULE PROFILER: Attributes
local attributesStart = ns.ModuleProfiler and ns.ModuleProfiler:Start()
-- Primary Attributes & True Stat Values
if ns.panel.attrText then
ns.panel.attrText:SetText(ns.GetAttributesText())
end
if ns.panel.tsvText then
ns.panel.tsvText:SetText(ns.GetTrueStatsText())
end
if ns.ModuleProfiler then
    ns.ModuleProfiler:Stop('Character.Attributes', attributesStart)
end
-- MODULE PROFILER: Stats
local statsStart = ns.ModuleProfiler and ns.ModuleProfiler:Start()
-- Secondary Stats (sorted by custom/spec priority or Blizzard default order)
local stats = ns.GetStats()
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

    row:SetText(
        ('%d. %s  %.1f%%'):format(
            i,
            key,
            tonumber(stats[key]) or 0
        )
    )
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

