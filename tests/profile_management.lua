local namespace = {}
local cachedInventory = {characters = {CharacterA = {items = {1, 2, 3}}}}
local qolPreferences = {combatHUD = true, inventoryWarning = false}
ArmoryPrototypeDB = {
    settings = {
        theme = 'stormwind',
        accentMode = 'custom',
        customColor = {0.1, 0.2, 0.3},
        factionEmblem = false,
        showMinimap = false,
        showGameMenu = false,
        qolDurabilityWarning = false,
        qolInventoryCapacity = false,
        qolWarningThreshold = 10,
        developerMode = true,
        autoGCEnabled = true,
        settingsPage = 'Profiles',
        settingsX = 120,
        settingsY = -80,
    },
    modules = {CharacterSheet = true, Bags = false, ActionBars = true},
    castBars = {player = {enabled = true, width = 300, texture = 'flat'}, target = {enabled = false}},
    statBars = {health = {enabled = true}},
    minimapModule = {shape = 'Circle', locked = false, drawerEnabled = false},
    questTracker = {preferredEngine = 'blizzard', retained = 'live'},
    orders = {[62] = {'live'}},
    priorityMode = 'live',
    showTrueStats = true,
    inventoryCache = cachedInventory,
    enhancedQoLPlus = qolPreferences,
    profileSystem = {
        profiles = {
            Default = {
                name = 'Modified Default',
                protected = false,
                settings = {legacyValue = 'preserve'},
            },
            Source = {
                name = 'Source',
                protected = false,
                settings = {
                    settings = {
                        theme = 'stormwind',
                        accentMode = 'custom',
                        customColor = {0.2, 0.3, 0.4},
                        qolInventoryCapacity = true,
                        settingsX = 500,
                        enhancedQoLPlus = {legacyNested = 'preserve'},
                    },
                    modules = {CharacterSheet = false, Bags = true},
                    scales = {global = 1.2, modules = {CharacterSheet = 1.1}},
                    layouts = {
                        TestFrame = {'CENTER', 'UIParent', 'CENTER', 90, 75},
                    },
                    layoutGrid = {show = true, snap = true},
                    statBars = {health = {enabled = false}},
                    minimapModule = {shape = 'Square', customPosition = true},
                    actionBars = {stanceBar = {x = 20}},
                    castBars = {player = {enabled = false, width = 250, texture = 'gradient'}, target = {enabled = true}},
                    questTracker = {
                        preferredEngine = 'armory',
                        legacyPreference = {preserve = true},
                    },
                    orders = {[62] = {'health', 'power'}},
                    whispers = {tabs = {'one'}, history = {'do not copy'}},
                    enhancedQoLPlus = {combatHUD = false},
                    inventoryCache = {characters = {ShouldNotCopy = true}},
                },
            },
        },
        characters = {},
    },
    inventoryUI = {
        profilePositions = {Source = {inventory = {x = 12, y = 24}}},
        profileLayouts = {Source = {itemsPerRow = 7}},
        profileCategories = {
            Source = {
                custom = {{name = 'Ore', rule = 'name:ore', priority = 3}},
                assignments = {[123] = 'Ore'},
                order = {'Ore'},
                pinned = {Ore = true},
                hidden = {},
                collapsed = {},
                sort = {},
            },
        },
        profileGroups = {Source = {Ore = 'Quality'}},
        characterBankLayouts = {Source = {itemsPerRow = 5}},
        warbandBankLayouts = {Source = {itemsPerRow = 6}},
    },
    whispers = {tabs = {'account'}, history = {'account history'}},
}

UIParent = {
    GetCenter = function() return 0, 0 end,
}
local combatLocked = false
InCombatLockdown = function() return combatLocked end
UnitGUID = function() return 'CharacterA' end
UnitName = function() return 'CharacterA' end
GetRealmName = function() return 'TestRealm' end
CreateFrame = function()
    return {
        RegisterEvent = function() end,
        UnregisterEvent = function() end,
        SetScript = function() end,
    }
end

local function loadAddonFile(path)
    local chunk, err = loadfile(path)
    assert(chunk, err)
    chunk('ArmoryPrototype', namespace)
end

loadAddonFile('Core/Settings.lua')
loadAddonFile('Core/ModuleManager.lua')
loadAddonFile('Core/ModuleDefaultsPatch.lua')
loadAddonFile('Core/ScaleManager.lua')
loadAddonFile('Core/LayoutManager.lua')

local frame = {points = {{'CENTER', 'UIParent', 'CENTER', 40, 25}}}
function frame:GetNumPoints() return #self.points end
function frame:GetPoint(index) return unpack(self.points[index]) end
function frame:GetCenter() return self.points[1][4], self.points[1][5] end
function frame:ClearAllPoints() self.points = {}; self.point = nil end
function frame:SetPoint(...)
    local point = {...}
    self.points[#self.points + 1] = point
    self.point = point
end
namespace.LayoutManager:Register('TestFrame', frame)

local relativeFrame = {}
local delayedFrame = {points = {}}
function delayedFrame:GetNumPoints() return #self.points end
function delayedFrame:GetPoint(index) return unpack(self.points[index]) end
function delayedFrame:GetCenter()
    local point = self.points[1]
    return point and point[4], point and point[5]
end
function delayedFrame:ClearAllPoints() self.points = {}; self.point = nil end
function delayedFrame:SetPoint(...)
    local point = {...}
    self.points[#self.points + 1] = point
    self.point = point
end
namespace.LayoutManager:Register('DelayedFrame', delayedFrame)
namespace.LayoutManager:ApplySavedPositions({
    DelayedFrame = {'CENTER', 'UIParent', 'CENTER', 55, 65},
})
delayedFrame:SetPoint('TOPRIGHT', relativeFrame, 'BOTTOMLEFT', 12, -9)
delayedFrame:SetPoint('BOTTOMLEFT', UIParent, 'BOTTOMLEFT', 32, 40)
namespace.LayoutManager:CapturePendingDefaults()
assert(delayedFrame.point[1] == 'CENTER')
assert(delayedFrame.point[4] == 55 and delayedFrame.point[5] == 65)
namespace.LayoutManager:ApplySavedPositions({})
assert(#delayedFrame.points == 2)
assert(delayedFrame.points[1][1] == 'TOPRIGHT')
assert(delayedFrame.points[1][2] == relativeFrame)
assert(delayedFrame.points[1][3] == 'BOTTOMLEFT')
assert(delayedFrame.points[1][4] == 12 and delayedFrame.points[1][5] == -9)
assert(delayedFrame.points[2][1] == 'BOTTOMLEFT')
assert(delayedFrame.points[2][2] == UIParent)
local frameAnchorBeforeCombat = frame.points[1]
combatLocked = true
assert(namespace.LayoutManager:ApplySavedPositions({
    TestFrame = {'CENTER', 'UIParent', 'CENTER', -20, -30},
}) == false)
assert(frame.points[1] == frameAnchorBeforeCombat)
combatLocked = false

namespace.ThemeManager = {
    DiscardPreview = function() end,
    Refresh = function() end,
}
local minimapRefreshShape
namespace.MinimapModule = {
    ResetPosition = function()
        ArmoryPrototypeDB.minimapModule.x = nil
        ArmoryPrototypeDB.minimapModule.y = nil
        ArmoryPrototypeDB.minimapModule.customPosition = false
    end,
    RefreshAppearance = function() end,
    RefreshProfile = function() minimapRefreshShape = ArmoryPrototypeDB.minimapModule.shape end,
}

local schemaChunk = assert(loadfile('Core/Profiles/ProfileSchema.lua'))
schemaChunk('ArmoryPrototype', namespace)
loadAddonFile('Core/ProfileManager.lua')
local manager = namespace.ProfileManager
local defaultSettingsBefore = manager:Initialize().profiles.Default.settings
ArmoryPrototypeDB.utilityBarProfiles = {
    Source = {entries = {{kind = 'item', id = 42}}, favorites = {['item:42'] = true}},
}
loadAddonFile('Modules/UtilityBar/ClassificationData.lua')
loadAddonFile('Modules/UtilityBar/Classification.lua')
loadAddonFile('Modules/UtilityBar/UtilityBar.lua')
namespace.UtilityBar.Discover = function() end
namespace.UtilityBar.Refresh = function() return true end
assert(manager:GetProfile('Default').protected == true)
assert(defaultSettingsBefore.legacyValue == 'preserve')
assert(manager:RenameProfile('Default', 'Renamed Default') == false)
assert(manager:DeleteProfile('Default') == false)
assert(manager:SetCharacterProfile('Default'))

local ok, result = manager:DuplicateProfile('Source', ' Source Copy ')
assert(ok and result == 'Source Copy')
assert(manager:DuplicateProfile('Source', 'source') == false)
assert(manager:DuplicateProfile('Source', 'bad\nname') == false)

local source = manager:GetProfileSettings('Source')
local copy = manager:GetProfileSettings('Source Copy')
assert(copy.settings.theme == source.settings.theme)
assert(copy.settings.qolInventoryCapacity == nil)
assert(copy.settings.settingsX == nil)
assert(copy.settings.enhancedQoLPlus == nil)
assert(copy.enhancedQoLPlus == nil)
assert(copy.inventoryCache == nil)
assert(copy.whispers.history == nil)
assert(copy.modules.CharacterSheet == false)
assert(copy.layouts.TestFrame[4] == 90 and copy.layouts.TestFrame[5] == 75)
assert(copy.questTracker.preferredEngine == 'armory')
assert(copy.questTracker.legacyPreference.preserve == true)
assert(ArmoryPrototypeDB.inventoryUI.profileCategories['Source Copy'].custom[1].rule == 'name:ore')
assert(ArmoryPrototypeDB.inventoryUI.profileCategories['Source Copy'].assignments[123] == 'Ore')
assert(ArmoryPrototypeDB.inventoryUI.profileLayouts['Source Copy'].itemsPerRow == 7)
assert(ArmoryPrototypeDB.inventoryUI.profilePositions['Source Copy'].inventory.x == 12)
assert(ArmoryPrototypeDB.inventoryUI.profileGroups['Source Copy'].Ore == 'Quality')
assert(ArmoryPrototypeDB.inventoryUI.characterBankLayouts['Source Copy'].itemsPerRow == 5)
assert(ArmoryPrototypeDB.inventoryUI.warbandBankLayouts['Source Copy'].itemsPerRow == 6)
assert(manager:GetProfileSettings('Source Copy').utilityBar.entries[1].id == 42)
ArmoryPrototypeDB.profileSystem.profiles['Source Copy'].settings.utilityBar.entries[1].id = 43
assert(ArmoryPrototypeDB.utilityBarProfiles.Source.entries[1].id == 42)
assert(manager:GetProfileSettings('Source').utilityBar.entries[1].id == 42)

copy.layouts.TestFrame[4] = -100
ArmoryPrototypeDB.profileSystem.profiles['Source Copy'].settings.layouts.TestFrame[4] = -100
ArmoryPrototypeDB.inventoryUI.profileCategories['Source Copy'].custom[1].rule = 'name:cloth'
assert(source.layouts.TestFrame[4] == 90)
assert(ArmoryPrototypeDB.profileSystem.profiles.Source.settings.layouts.TestFrame[4] == 90)
assert(ArmoryPrototypeDB.inventoryUI.profileCategories.Source.custom[1].rule == 'name:ore')

assert(manager:SaveCurrentToProfile('Source', true))
local savedSource = manager:GetProfileSettings('Source')
assert(savedSource.enhancedQoLPlus.combatHUD == false)
assert(savedSource.settings.enhancedQoLPlus.legacyNested == 'preserve')
assert(savedSource.settings.theme == 'stormwind')
assert(savedSource.castBars.player.width == 300)
assert(savedSource.castBars.player.enabled == false)
assert(savedSource.castBars.player.texture == 'flat')
assert(savedSource.modules.CharacterSheet == true and savedSource.modules.Bags == false)
assert(ArmoryPrototypeDB.enhancedQoLPlus == qolPreferences)

local defaultCopyOK = manager:DuplicateProfile('Default', 'Default Copy')
assert(defaultCopyOK)
local defaultCopy = manager:GetProfileSettings('Default Copy')
assert(defaultCopy.settings.theme == 'modernarmory')
assert(defaultCopy.modules.CharacterSheet == true)
assert(defaultCopy.modules.Bags == true)
assert(defaultCopy.modules.UnitFrames == nil)
assert(defaultCopy.questTracker.preferredEngine == 'blizzard')
assert(ArmoryPrototypeDB.inventoryCache == cachedInventory)
assert(ArmoryPrototypeDB.enhancedQoLPlus == qolPreferences)

local persistedCategory = ArmoryPrototypeDB.inventoryUI.profileCategories['Source Copy'].custom[1].rule
loadAddonFile('Core/ProfileManager.lua')
manager = namespace.ProfileManager
assert(manager:GetProfileSettings('Source Copy').settings.theme == 'stormwind')
assert(ArmoryPrototypeDB.inventoryUI.profileCategories['Source Copy'].custom[1].rule == persistedCategory)

local characterData = manager:GetCharacterData()
characterData.profile = 'Source Copy'
namespace.SetSetting('theme', 'modernarmory')
assert(manager:ApplyProfile('Source Copy'))
assert(namespace.GetSetting('theme') == 'modernarmory')
assert(ArmoryPrototypeDB.questTracker.preferredEngine == 'blizzard')
assert(ArmoryPrototypeDB.questTracker.retained == 'live')
assert(ArmoryPrototypeDB.statBars.health.enabled == true)
assert(ArmoryPrototypeDB.minimapModule.shape == 'Square')
assert(minimapRefreshShape == 'Square','applying a profile must refresh its minimap shape')
assert(ArmoryPrototypeDB.minimapModule.locked == false)
assert(ArmoryPrototypeDB.minimapModule.drawerEnabled == false)
assert(ArmoryPrototypeDB.orders[62][1] == 'live')
assert(ArmoryPrototypeDB.priorityMode == 'live')
assert(ArmoryPrototypeDB.showTrueStats == true)
assert(ArmoryPrototypeDB.whispers.tabs[1] == 'account')
assert(ArmoryPrototypeDB.whispers.history[1] == 'account history')
assert(ArmoryPrototypeDB.settings.qolDurabilityWarning == false)
assert(ArmoryPrototypeDB.settings.qolInventoryCapacity == false)
assert(ArmoryPrototypeDB.settings.qolWarningThreshold == 10)
assert(ArmoryPrototypeDB.settings.developerMode == true)
assert(ArmoryPrototypeDB.settings.settingsX == 120)
assert(ArmoryPrototypeDB.modules.CharacterSheet == false)
assert(ArmoryPrototypeDB.modules.Bags == true)
assert(namespace.ModuleManager:IsEnabled('CharacterSheet'))
assert(namespace.ModuleManager:IsEnabled('Bags'))
assert(namespace.ModuleManager:NeedsReload())
assert(ArmoryPrototypeDB.modules.ActionBars == true)
assert(ArmoryPrototypeDB.castBars.player.enabled == true)
assert(ArmoryPrototypeDB.castBars.player.width == 250)
assert(ArmoryPrototypeDB.castBars.player.texture == 'gradient')
assert(ArmoryPrototypeDB.castBars.target.enabled == false)
assert(frame.point[4] == -100)

assert(manager:ApplyProfile('Default'))
assert(manager:GetActiveProfileName() == 'Source Copy')
assert(namespace.GetSetting('theme') == 'modernarmory')
assert(ArmoryPrototypeDB.questTracker.preferredEngine == 'blizzard')
assert(ArmoryPrototypeDB.questTracker.retained == 'live')
assert(ArmoryPrototypeDB.statBars.health.enabled == true)
assert(ArmoryPrototypeDB.minimapModule.shape == 'Circle')
assert(minimapRefreshShape == 'Circle','Default must refresh the default minimap shape')
assert(ArmoryPrototypeDB.modules.CharacterSheet == true)
assert(ArmoryPrototypeDB.modules.Bags == true)
assert(ArmoryPrototypeDB.modules.UnitFrames == false)
assert(frame.point[4] == 40 and frame.point[5] == 25)
assert(manager:GetProfileSettings('Default').legacyValue == 'preserve')
assert(ArmoryPrototypeDB.settings.qolDurabilityWarning == false)
assert(ArmoryPrototypeDB.inventoryCache == cachedInventory)
assert(ArmoryPrototypeDB.enhancedQoLPlus == qolPreferences)

characterData.specProfiles[62] = 'Source Copy'
local secondCharacter = {profile = 'Source Copy', specProfiles = {}}
ArmoryPrototypeDB.profileSystem.characters.CharacterB = secondCharacter
assert(manager:IsSharedProfile('Source Copy'))
assert(manager:SaveCurrentToProfile('Source Copy', false))
assert(manager:SaveCurrentToProfile('Source Copy', true))
assert(ArmoryPrototypeDB.profileSystem.characters.CharacterA.specProfiles[62] == 'Source Copy')
assert(ArmoryPrototypeDB.profileSystem.characters.CharacterB.profile == 'Source Copy')

assert(manager:CreateProfile('External Theme'))
local legacyTheme = manager:GetProfileSettings('External Theme')
legacyTheme.settings.theme = 'example.pack.custom'
assert(manager:UpdateProfileSettings('External Theme', legacyTheme))
namespace.SetSetting('theme', 'example.pack.custom')
assert(manager:SaveCurrentToProfile('External Theme', true))
loadAddonFile('Core/ProfileManager.lua')
manager = namespace.ProfileManager
assert(manager:GetProfileSettings('External Theme').settings.theme == 'example.pack.custom')
namespace.SetSetting('theme', 'stormwind')
assert(manager:ApplyProfile('Default'))
assert(namespace.GetSetting('theme') == 'stormwind')
assert(manager:ApplyProfile('External Theme'))
assert(namespace.GetSetting('theme') == 'stormwind')

local activeBeforeCreation = manager:GetActiveProfileName()
assert(manager:CreateProfile('Clean'))
local clean = manager:GetProfileSettings('Clean')
assert(clean.modules.ActionBars and clean.modules.Bags and clean.modules.CharacterSheet)
assert(next(clean.layouts) == nil)
assert(manager:GetActiveProfileName() == activeBeforeCreation)

characterData.profile = 'Clean'
assert(manager:ApplyProfile('Clean'))
characterData.specProfiles[63] = 'Clean'
assert(manager:IsSharedProfile('Clean'))
namespace.ModuleManager:BeginChanges()
assert(namespace.ModuleManager:SetPendingEnabled('Bags', false))
assert(namespace.ModuleManager:ApplyPending())
assert(manager:GetProfileSettings('Clean').modules.Bags == false)
characterData.specProfiles[63] = nil
ArmoryPrototypeDB.scales = {global = 1.3, modules = {ActionBars = 1.2}}
assert(manager:SaveCurrentToProfile('Clean', false))
ArmoryPrototypeDB.scales.global = 0.8
ArmoryPrototypeDB.scales.modules.ActionBars = 0.7
assert(manager:ApplyProfile('Clean'))
assert(ArmoryPrototypeDB.scales.global == 1.3)
assert(ArmoryPrototypeDB.scales.modules.ActionBars == 1.2)
assert(manager:DuplicateProfile('Clean', 'Clean Copy'))
assert(manager:GetProfileSettings('Clean Copy').modules.Bags == false)
assert(not namespace.ModuleManager:IsPreferenceEnabled('Bags'))
namespace.UtilityBar:GetProfileConfig('Clean').entries = {{kind = 'toy', id = 456}}
assert(manager:DuplicateProfile('Clean', 'Utility Copy'))
assert(manager:GetProfileSettings('Utility Copy').utilityBar.entries[1].id == 456)
assert(manager:RenameProfile('Utility Copy', 'Utility Renamed'))
assert(manager:GetProfileSettings('Utility Renamed').utilityBar.entries[1].id == 456)
assert(manager:DeleteProfile('Utility Renamed', true))
assert(not manager:GetProfileSettings('Utility Renamed'))

local resetSettings = manager:GetProfileSettings('Clean')
resetSettings.layouts.TestFrame = {'CENTER', 'UIParent', 'CENTER', 123, 456}
resetSettings.layoutGrid.snap = true
resetSettings.modules.customUnknown = 'keep'
assert(manager:UpdateProfileSettings('Clean', resetSettings))
assert(not manager:ResetProfile('Clean', false))
assert(manager:ResetProfile('Clean', true))
resetSettings = manager:GetProfileSettings('Clean')
assert(#resetSettings.utilityBar.entries == 0)
assert(ArmoryPrototypeDB.utilityBarProfiles.Source.entries[1].id == 42, 'legacy configuration must remain intact')
assert(resetSettings.modules.Bags == true and resetSettings.modules.customUnknown == 'keep')
assert(next(resetSettings.layouts) == nil and not resetSettings.layoutGrid.snap)
assert(characterData.profile == 'Clean')
assert(not manager:ResetProfile('Default', true))
assert(ArmoryPrototypeDB.enhancedQoLPlus == qolPreferences)

GetSpecialization = function() return 1 end
GetSpecializationInfo = function() return 62 end
characterData.specProfilesEnabled = true
characterData.specProfiles[62] = 'Clean'
local another = {profile = 'Clean', specProfiles = {[62] = 'Clean'}}
ArmoryPrototypeDB.profileSystem.characters.CharacterC = another
assert(manager:SelectAndApplyProfile('Clean'))
assert(manager:DeleteProfile('Clean', false))
assert(not manager:GetProfile('Clean'))
assert(characterData.profile == 'Default' and characterData.specProfiles[62] == 'Default')
assert(another.profile == 'Default' and another.specProfiles[62] == 'Default')
assert(manager:GetActiveProfileName() == 'Default')
assert(manager:GetProfile('Clean Copy'))
assert(ArmoryPrototypeDB.inventoryCache == cachedInventory)

print('Profile management tests passed.')
