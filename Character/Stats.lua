-- Extracted from original working source.
local addonName, ns = ...

-- ============================================================================
-- 4. CHARACTER ATTRIBUTE & STAT CALCULATION HELPERS
-- ============================================================================

-- Fetches current secondary stat percentages
function ns.GetStats()
  local function Read(fn)
    if type(fn) ~= 'function' then return nil end
    local value = fn()
    if type(issecretvalue) == 'function' and issecretvalue(value) then return nil end
    return type(value) == 'number' and value or nil
  end
  local vers
  if type(GetCombatRatingBonus) == 'function' and type(CR_VERSATILITY_DAMAGE_DONE) == 'number' then
    vers = Read(function() return GetCombatRatingBonus(CR_VERSATILITY_DAMAGE_DONE) end)
  end
  return {['Critical Strike']=Read(GetCritChance), ['Haste']=Read(GetHaste),
    ['Mastery']=Read(GetMasteryEffect), ['Versatility']=vers}
end

-- Calculates raw rating, effective rating after diminishing returns, and rating lost to DR
-- The game returns rating-derived bonus after DR. Reverse the configured
-- brackets to estimate pre-DR progress; do not treat this as a verified rating
-- conversion for every specialization (especially Mastery).
local lastValid = {}
local function Safe(value)
  if type(issecretvalue) == 'function' and issecretvalue(value) then return nil end
  if type(value) ~= 'number' or value ~= value then return nil end
  return value
end
local definitions = {
  ['Critical Strike'] = function() return CR_CRIT_SPELL or 11 end,
  ['Haste'] = function() return CR_HASTE_SPELL or 20 end,
  ['Mastery'] = function() return CR_MASTERY or 26 end,
  ['Versatility'] = function() return CR_VERSATILITY_DAMAGE_DONE or 29 end,
}
function ns.GetStatBarData(name, displayPct)
  if InCombatLockdown and InCombatLockdown() then return lastValid[name] end
  local id = definitions[name] and definitions[name]()
  if not id or not GetCombatRating or not GetCombatRatingBonus then return lastValid[name] end
  local rating = Safe(GetCombatRating(id))
  local effectivePct = Safe(GetCombatRatingBonus(id))
  if not rating or not effectivePct then return lastValid[name] end
  if rating <= 0 then return {name=name,display=Safe(displayPct),rating=0,effective=0,lost=0,rawPct=0,progress=0,approximate=true} end
  local brackets = ns.drBrackets or {}
  if #brackets == 0 then return lastValid[name] end
  local rawPct, remaining, previous, nextLimit, startLimit = 0, math.max(0,effectivePct), 0, nil, 0
  local lastMult = 1
  for _, bracket in ipairs(brackets) do
    local width = math.max(0,bracket.limit - previous)
    local mult = bracket.mult
    if not mult or mult <= 0 then return lastValid[name] end
    local contribution = width * mult
    if remaining < contribution then
      rawPct = rawPct + remaining / mult
      startLimit, nextLimit = previous, bracket.limit
      remaining = 0
      break
    end
    rawPct = rawPct + width
    remaining = remaining - contribution
    previous = bracket.limit
    lastMult = mult
  end
  if not nextLimit then
    rawPct = rawPct + remaining / lastMult
    startLimit, nextLimit = previous, nil
  end
  local progress = nextLimit and math.max(0,math.min(1,(rawPct-startLimit)/(nextLimit-startLimit))) or 1
  local effectiveRating = rawPct > 0 and math.floor(rating * effectivePct / rawPct + .5) or rating
  effectiveRating = math.max(0,math.min(rating,effectiveRating))
  local data = {name=name, display=Safe(displayPct), rating=rating,
    effective=effectiveRating, lost=rating-effectiveRating, rawPct=rawPct,
    nextLimit=nextLimit, progress=progress, approximate=true}
  lastValid[name] = data
  return data
end
function ns.CalcTrueStat(crID)
  local name
  for key, getID in pairs(definitions) do if getID() == crID then name = key break end end
  local data = name and ns.GetStatBarData(name)
  if not data then return 0, 0, 0 end
  return data.rating, data.effective, data.lost
end

-- Formats all four secondary stats with diminishing returns status for the TRUE STAT VALUES panel
function ns.GetTrueStatsText()
  local defs = {
    { 'Crit',    CR_CRIT_SPELL or 11 },
    { 'Haste',   CR_HASTE_SPELL or 20 },
    { 'Mastery', CR_MASTERY or 26 },
    { 'Vers',    CR_VERSATILITY_DAMAGE_DONE or 29 },
  }
  local lines = {}
  for _, d in ipairs(defs) do
    local raw, eff, lost = ns.CalcTrueStat(d[2])
    if lost > 0 then
      lines[#lines + 1] = ('%s: %d  |cffff6666(-%d DR)|r'):format(d[1], eff, lost)
    else
      lines[#lines + 1] = ('%s: %d  |cff888888(No DR)|r'):format(d[1], raw)
    end
  end
  return table.concat(lines, '\n')
end

-- Formats Max Health, Max Resource, Primary Stat, and Stamina for the ATTRIBUTES panel
function ns.GetAttributesText()
  local hp = UnitHealthMax('player') or 0
  local powerType, powerToken = UnitPowerType('player')
  local powerMax = UnitPowerMax('player', powerType) or 0
  local powerLabel = (powerToken and _G[powerToken]) or 'Resource'

  local specIndex = GetSpecialization()
  local primaryID = specIndex and select(6, GetSpecializationInfo(specIndex))
  if not ns.primaryStatLabels[primaryID] then
    primaryID = 4 -- Fallback to Intellect if no spec selected
  end
  local primaryVal = select(2, UnitStat('player', primaryID)) or 0
  local stamVal = select(2, UnitStat('player', 3)) or 0

  return ('Health: %s   |   %s: %s\n%s: %s   |   Stamina: %s'):format(
    BreakUpLargeNumbers(hp),
    powerLabel,
    BreakUpLargeNumbers(powerMax),
    ns.primaryStatLabels[primaryID],
    BreakUpLargeNumbers(primaryVal),
    BreakUpLargeNumbers(stamVal)
  )
end

