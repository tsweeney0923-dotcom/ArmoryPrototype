-- Extracted from original working source.
local addonName, ns = ...

-- ============================================================================
-- 4. CHARACTER ATTRIBUTE & STAT CALCULATION HELPERS
-- ============================================================================

-- Fetches current secondary stat percentages
function ns.GetStats()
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
function ns.CalcTrueStat(crID)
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
  for _, b in ipairs(ns.drBrackets) do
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

