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
    modules = {},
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
                    castBars = {player = {enabled = false}},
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
local editModeActive = false
local activeSpecID = 62
InCombatLockdown = function() return combatLocked end
EditModeManagerFrame = {
    IsShown = function() return editModeActive end,
}
UnitGUID = function() return 'CharacterA' end
UnitName = function() return 'CharacterA' end
GetRealmName = function() return 'TestRealm' end
GetSpecialization = function() return 1 end
GetSpecializationInfo = function() return activeSpecID end
CreateFrame = function()
    return {
        RegisterEvent = function() end,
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

assert(namespace.LayoutManager:Begin())
frame:ClearAllPoints()
frame:SetPoint('CENTER', UIParent, 'CENTER', 100, 80)
assert(namespace.LayoutManager:Preview('TestFrame'))
assert(namespace.LayoutManager:Apply())
assert(ArmoryPrototypeDB.layouts.TestFrame[4] == 100)
assert(ArmoryPrototypeDB.layouts.TestFrame[5] == 80)

assert(namespace.LayoutManager:Begin())
frame:ClearAllPoints()
frame:SetPoint('CENTER', UIParent, 'CENTER', 200, 160)
assert(namespace.LayoutManager:Preview('TestFrame'))
assert(namespace.LayoutManager:Cancel())
assert(frame.points[1][4] == 100 and frame.points[1][5] == 80)

assert(namespace.LayoutManager:Begin())
editModeActive = true
assert(namespace.LayoutManager:Apply() == false)
editModeActive = false
assert(namespace.LayoutManager:Cancel())

namespace.ThemeManager = {
    DiscardPreview = function() end,
    Refresh = function() end,
}
namespace.MinimapModule = {
    ResetPosition = function()
        ArmoryPrototypeDB.minimapModule.x = nil
        ArmoryPrototypeDB.minimapModule.y = nil
        ArmoryPrototypeDB.minimapModule.customPosition = false
    end,
    RefreshAppearance = function() end,
}

loadAddonFile('Core/ProfileManager.lua')
local manager = namespace.ProfileManager
local defaultSettingsBefore = manager:Initialize().profiles.Default.settings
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
assert(manager:ApplyProfile('Source Copy'))
assert(namespace.GetSetting('theme') == 'stormwind')
assert(ArmoryPrototypeDB.questTracker.preferredEngine == 'armory')
assert(ArmoryPrototypeDB.questTracker.legacyPreference.preserve == true)
assert(ArmoryPrototypeDB.settings.qolDurabilityWarning == false)
assert(ArmoryPrototypeDB.settings.qolInventoryCapacity == false)
assert(ArmoryPrototypeDB.settings.qolWarningThreshold == 10)
assert(ArmoryPrototypeDB.settings.developerMode == true)
assert(ArmoryPrototypeDB.settings.settingsX == 120)
assert(ArmoryPrototypeDB.modules.CharacterSheet == false)
assert(ArmoryPrototypeDB.modules.Bags == true)
assert(frame.point[4] == -100)

assert(manager:ApplyProfile('Default'))
assert(manager:GetActiveProfileName() == 'Source Copy')
assert(namespace.GetSetting('theme') == 'modernarmory')
assert(ArmoryPrototypeDB.questTracker.preferredEngine == 'blizzard')
assert(ArmoryPrototypeDB.modules.CharacterSheet == true)
assert(ArmoryPrototypeDB.modules.Bags == true)
assert(ArmoryPrototypeDB.modules.UnitFrames == false)
assert(frame.point[4] == 40 and frame.point[5] == 25)
assert(next(ArmoryPrototypeDB.actionBars) == nil)
assert(next(ArmoryPrototypeDB.castBars) == nil)
assert(ArmoryPrototypeDB.layoutGrid.show == false)
assert(ArmoryPrototypeDB.layoutGrid.snap == false)
assert(next(ArmoryPrototypeDB.orders) == nil)
assert(manager:GetProfileSettings('Default').legacyValue == 'preserve')
assert(ArmoryPrototypeDB.settings.qolDurabilityWarning == false)
assert(ArmoryPrototypeDB.inventoryCache == cachedInventory)
assert(ArmoryPrototypeDB.enhancedQoLPlus == qolPreferences)

characterData.specProfiles[62] = 'Source Copy'
local secondCharacter = {profile = 'Source Copy', specProfiles = {}}
ArmoryPrototypeDB.profileSystem.characters.CharacterB = secondCharacter
assert(manager:IsSharedProfile('Source Copy'))
assert(manager:SaveCurrentToProfile('Source Copy', false) == false)
assert(manager:SaveCurrentToProfile('Source Copy', true))
assert(ArmoryPrototypeDB.profileSystem.characters.CharacterA.specProfiles[62] == 'Source Copy')
assert(ArmoryPrototypeDB.profileSystem.characters.CharacterB.profile == 'Source Copy')

assert(manager:CreateProfile('External Theme'))
namespace.SetSetting('theme', 'example.pack.custom')
assert(manager:SaveCurrentToProfile('External Theme', true))
loadAddonFile('Core/ProfileManager.lua')
manager = namespace.ProfileManager
assert(manager:GetProfileSettings('External Theme').settings.theme == 'example.pack.custom')
assert(manager:ApplyProfile('Default'))
assert(namespace.GetSetting('theme') == 'modernarmory')
assert(manager:ApplyProfile('External Theme'))
assert(namespace.GetSetting('theme') == 'example.pack.custom')

characterData.profile = 'Source Copy'
characterData.specProfiles[62] = 'Source Copy'
characterData.specProfiles[63] = 'Default Copy'
local sourceCopyTheme = manager:GetProfileSettings('Source Copy').settings.theme
activeSpecID = 62
manager:SetSpecProfilesEnabled(true)
assert(manager:GetActiveProfileName() == 'Source Copy')
assert(namespace.GetSetting('theme') == sourceCopyTheme)

activeSpecID = 63
assert(manager:SyncSpecializationProfile(false))
assert(manager:GetActiveProfileName() == 'Default Copy')
assert(namespace.GetSetting('theme') == 'modernarmory')

activeSpecID = 64
assert(manager:SyncSpecializationProfile(false))
assert(manager:GetActiveProfileName() == 'Source Copy')
assert(namespace.GetSetting('theme') == sourceCopyTheme)
assert(ArmoryPrototypeDB.settings.qolDurabilityWarning == false)
assert(ArmoryPrototypeDB.enhancedQoLPlus == qolPreferences)

assert(manager:CreateProfile('Lifecycle'))
characterData.specProfiles[99] = 'Lifecycle'
activeSpecID = 99
assert(manager:RenameProfile('Lifecycle', 'Lifecycle Renamed'))
assert(characterData.specProfiles[99] == 'Lifecycle Renamed')
assert(manager:GetActiveProfileName() == 'Lifecycle Renamed')
assert(manager:GetProfile('Lifecycle') == nil)
assert(manager:GetProfile('Lifecycle Renamed').name == 'Lifecycle Renamed')
loadAddonFile('Core/ProfileManager.lua')
manager = namespace.ProfileManager
characterData = manager:GetCharacterData()
assert(characterData.specProfiles[99] == 'Lifecycle Renamed')
assert(manager:GetActiveProfileName() == 'Lifecycle Renamed')
assert(manager:DeleteProfile('Lifecycle Renamed', true))
assert(characterData.specProfiles[99] == nil)
assert(manager:GetProfile('Lifecycle Renamed') == nil)
assert(manager:GetActiveProfileName() == 'Source Copy')

print('Profile management tests passed.')
