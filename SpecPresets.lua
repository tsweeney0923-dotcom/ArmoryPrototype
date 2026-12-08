local addonName, ns = ...

ns.blizzDefaultOrder = {'Critical Strike', 'Haste', 'Mastery', 'Versatility'}

ns.specPresets = {
  -- Death Knight
  [250] = {'Critical Strike', 'Mastery', 'Versatility', 'Haste'}, -- Blood
  [251] = {'Mastery', 'Critical Strike', 'Haste', 'Versatility'}, -- Frost
  [252] = {'Mastery', 'Critical Strike', 'Haste', 'Versatility'}, -- Unholy

  -- Demon Hunter
  [577] = {'Critical Strike', 'Mastery', 'Haste', 'Versatility'}, -- Havoc
  [581] = {'Haste', 'Critical Strike', 'Versatility', 'Mastery'}, -- Vengeance

  -- Druid
  [102] = {'Mastery', 'Haste', 'Critical Strike', 'Versatility'}, -- Balance
  [103] = {'Mastery', 'Critical Strike', 'Haste', 'Versatility'}, -- Feral
  [104] = {'Haste', 'Versatility', 'Mastery', 'Critical Strike'}, -- Guardian
  [105] = {'Haste', 'Mastery', 'Versatility', 'Critical Strike'}, -- Restoration

  -- Evoker
  [1467] = {'Mastery', 'Critical Strike', 'Haste', 'Versatility'}, -- Devastation
  [1468] = {'Mastery', 'Critical Strike', 'Haste', 'Versatility'}, -- Preservation
  [1473] = {'Mastery', 'Haste', 'Critical Strike', 'Versatility'}, -- Augmentation

  -- Hunter
  [253] = {'Haste', 'Critical Strike', 'Mastery', 'Versatility'}, -- Beast Mastery
  [254] = {'Critical Strike', 'Mastery', 'Versatility', 'Haste'}, -- Marksmanship
  [255] = {'Mastery', 'Critical Strike', 'Haste', 'Versatility'}, -- Survival

  -- Mage
  [62]  = {'Haste', 'Mastery', 'Critical Strike', 'Versatility'}, -- Arcane
  [63]  = {'Haste', 'Versatility', 'Mastery', 'Critical Strike'}, -- Fire
  [64]  = {'Mastery', 'Critical Strike', 'Haste', 'Versatility'}, -- Frost

  -- Monk
  [268] = {'Versatility', 'Critical Strike', 'Mastery', 'Haste'}, -- Brewmaster
  [270] = {'Haste', 'Critical Strike', 'Versatility', 'Mastery'}, -- Mistweaver
  [269] = {'Haste', 'Mastery', 'Critical Strike', 'Versatility'}, -- Windwalker

  -- Paladin
  [65]  = {'Haste', 'Mastery', 'Critical Strike', 'Versatility'}, -- Holy
  [66]  = {'Haste', 'Mastery', 'Versatility', 'Critical Strike'}, -- Protection
  [70]  = {'Mastery', 'Critical Strike', 'Haste', 'Versatility'}, -- Retribution

  -- Priest
  [256] = {'Haste', 'Critical Strike', 'Mastery', 'Versatility'}, -- Discipline
  [257] = {'Critical Strike', 'Mastery', 'Versatility', 'Haste'}, -- Holy
  [258] = {'Haste', 'Mastery', 'Critical Strike', 'Versatility'}, -- Shadow

  -- Rogue
  [259] = {'Critical Strike', 'Mastery', 'Haste', 'Versatility'}, -- Assassination
  [260] = {'Haste', 'Critical Strike', 'Versatility', 'Mastery'}, -- Outlaw
  [261] = {'Mastery', 'Critical Strike', 'Versatility', 'Haste'}, -- Subtlety

  -- Shaman
  [262] = {'Mastery', 'Haste', 'Critical Strike', 'Versatility'}, -- Elemental
  [263] = {'Haste', 'Mastery', 'Critical Strike', 'Versatility'}, -- Enhancement
  [264] = {'Critical Strike', 'Versatility', 'Haste', 'Mastery'}, -- Restoration

  -- Warlock
  [265] = {'Mastery', 'Haste', 'Critical Strike', 'Versatility'}, -- Affliction
  [266] = {'Haste', 'Critical Strike', 'Mastery', 'Versatility'}, -- Demonology
  [267] = {'Haste', 'Mastery', 'Critical Strike', 'Versatility'}, -- Destruction

  -- Warrior
  [71]  = {'Critical Strike', 'Haste', 'Mastery', 'Versatility'}, -- Arms
  [72]  = {'Haste', 'Mastery', 'Critical Strike', 'Versatility'}, -- Fury
  [73]  = {'Haste', 'Critical Strike', 'Versatility', 'Mastery'}, -- Protection
}
