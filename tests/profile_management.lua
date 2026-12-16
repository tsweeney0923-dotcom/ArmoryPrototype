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
                    orders = {62 = {'health', 'power'}},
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
InCombatLockdown = function() return false end
UnitGUID = function() return 'CharacterA' end
UnitName = function() return 'CharacterA' end
GetRealmName = function() return 'TestRealm' end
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

local frame = {point = {'CENTER', 'UIParent', 'CENTER', 40, 25}}
function frame:GetPoint() return unpack(self.point) end
function frame:GetCenter() return self.point[4], self.point[5] end
function frame:ClearAllPoints() self.point = nil end
function frame:SetPoint(...) self.point = {...} end
namespace.LayoutManager:Register('TestFrame', frame)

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
assert(copy.enhancedQoLPlus == nil)
assert(copy.inventoryCache == nil)
assert(copy.whispers.history == nil)
assert(copy.modules.CharacterSheet == false)
assert(copy.layouts.TestFrame[4] == 90 and copy.layouts.TestFrame[5] == 75)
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

local defaultCopyOK = manager:DuplicateProfile('Default', 'Default Copy')
assert(defaultCopyOK)
local defaultCopy = manager:GetProfileSettings('Default Copy')
assert(defaultCopy.settings.theme == 'Modern Armory')
assert(defaultCopy.modules.CharacterSheet == true)
assert(defaultCopy.modules.Bags == true)
assert(defaultCopy.modules.UnitFrames == nil)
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
assert(manager:SaveCurrentToProfile('Source Copy', false) == false)
assert(manager:SaveCurrentToProfile('Source Copy', true))
assert(ArmoryPrototypeDB.profileSystem.characters.CharacterA.specProfiles[62] == 'Source Copy')
assert(ArmoryPrototypeDB.profileSystem.characters.CharacterB.profile == 'Source Copy')

print('Profile management tests passed.')
