local namespace = {InventoryCategories = {}}
local liveTabs = {
    [1] = {2, 4},
    [2] = {7},
}
local frames = {}
CreateFrame = function()
    local frame = {}
    function frame:RegisterEvent() end
    function frame:SetScript(_, handler) self.handler = handler end
    frames[#frames + 1] = frame
    return frame
end
Enum = {BankType = {Character = 1, Account = 2}}
C_Bank = {
    FetchPurchasedBankTabIDs = function(bankType)
        if bankType == 3 then error('unavailable bank data') end
        return liveTabs[bankType]
    end,
}
SlashCmdList = {}

assert(loadfile('Modules/Bags/BankWindow.lua'))('ArmoryPrototype', namespace)
local bank = namespace.BankWindow
local snapshot = {
    tabIDs = {2, 3, 4},
    tabs = {
        [2] = {name = 'Live character tab', slots = {[1] = {id = 10}}},
        [3] = {name = 'Cached-only tab', slots = {[1] = {id = 20}}},
        [4] = {name = 'Live warband tab', slots = {[1] = {id = 30}}},
    },
}
local warbandSnapshot = {
    tabIDs = {6, 7},
    tabs = {
        [6] = {name = 'Cached warband tab', slots = {[1] = {id = 40}}},
        [7] = {name = 'Live warband tab', slots = {[1] = {id = 50}}},
    },
}
local characterLiveOnly = {cacheView = 'liveOnly'}
local characterCachedAndLive = {cacheView = 'cachedAndLive'}
local warbandCachedAndLive = {cacheView = 'cachedAndLive'}
local warbandLiveOnly = {cacheView = 'liveOnly'}
local characterBank = Enum.BankType.Character
local warbandBank = Enum.BankType.Account

local function equalIDs(actual, expected)
    assert(#actual == #expected)
    for index, value in ipairs(expected) do
        assert(actual[index] == value)
    end
end

-- A live bank uses the eligible live tab list in either preference mode.
local liveCharacterTabs, characterCacheAllowed =
    bank:GetVisibleTabIDs(true, characterBank, characterLiveOnly, snapshot)
equalIDs(liveCharacterTabs, {2, 4})
assert(not characterCacheAllowed, 'liveOnly must exclude cached item fallback from live tabs')
local liveWarbandTabs, warbandCacheAllowed =
    bank:GetVisibleTabIDs(true, warbandBank, warbandCachedAndLive, warbandSnapshot)
equalIDs(liveWarbandTabs, {7})
assert(warbandCacheAllowed, 'cachedAndLive may supplement supported live tabs')
local liveWarbandOnlyTabs, warbandOnlyCacheAllowed =
    bank:GetVisibleTabIDs(true, warbandBank, warbandLiveOnly, warbandSnapshot)
equalIDs(liveWarbandOnlyTabs, {7})
assert(not warbandOnlyCacheAllowed)

-- Cached liveOnly browsing must not reintroduce snapshot-only tabs.
local noCachedCharacterTabs, noCharacterCache =
    bank:GetVisibleTabIDs(false, characterBank, characterLiveOnly, snapshot)
equalIDs(noCachedCharacterTabs, {})
assert(not noCharacterCache)
local noCachedWarbandTabs, noWarbandCache =
    bank:GetVisibleTabIDs(false, warbandBank, warbandLiveOnly, warbandSnapshot)
equalIDs(noCachedWarbandTabs, {})
assert(not noWarbandCache)

-- cachedAndLive retains read-only snapshots, including cached-only tab IDs.
local cachedCharacter = bank:GetVisibleTabIDs(false, characterBank, characterCachedAndLive, snapshot)
equalIDs(cachedCharacter, {2, 3, 4})
local cachedWarband = bank:GetVisibleTabIDs(false, warbandBank, warbandCachedAndLive, warbandSnapshot)
equalIDs(cachedWarband, {6, 7})
local _, cachedDataAllowed =
    bank:GetVisibleTabIDs(true, characterBank, characterCachedAndLive, snapshot)
assert(cachedDataAllowed, 'cachedAndLive should allow cached item fallback')
assert(snapshot.tabIDs[2] == 3 and snapshot.tabs[3].slots[1].id == 20)
assert(warbandSnapshot.tabIDs[1] == 6 and warbandSnapshot.tabs[6].slots[1].id == 40)

-- Preference changes take effect on the next refresh without deleting cached data.
characterLiveOnly.cacheView = 'cachedAndLive'
local switchedTabs, switchedCacheAllowed =
    bank:GetVisibleTabIDs(false, characterBank, characterLiveOnly, snapshot)
equalIDs(switchedTabs, {2, 3, 4})
assert(switchedCacheAllowed)
characterLiveOnly.cacheView = 'liveOnly'
local switchedBackTabs, switchedBackCache =
    bank:GetVisibleTabIDs(false, characterBank, characterLiveOnly, snapshot)
equalIDs(switchedBackTabs, {})
assert(not switchedBackCache)
equalIDs(bank:GetVisibleTabIDs(false, characterBank, characterCachedAndLive, nil), {})
equalIDs(bank:GetVisibleTabIDs(false, characterBank, characterCachedAndLive, {}), {})
local reopenedTabs, reopenedCache =
    bank:GetVisibleTabIDs(true, characterBank, characterLiveOnly, snapshot)
equalIDs(reopenedTabs, {2, 4})
assert(not reopenedCache and snapshot.tabs[3].slots[1].id == 20)

local cachedButton = {scripts = {}}
function cachedButton:SetScript(event, handler) self.scripts[event] = handler end
local tooltipLines = {}
GameTooltip = {
    SetOwner = function() end,
    SetHyperlink = function(_, link) assert(link == 'item:20') end,
    AddLine = function(_, line) tooltipLines[#tooltipLines + 1] = line end,
    Show = function() end,
}
bank:ConfigureCachedButton(cachedButton)
assert(cachedButton.scripts.OnClick == nil and cachedButton.scripts.OnDragStart == nil
    and cachedButton.scripts.OnReceiveDrag == nil, 'cached items must remain read-only')
cachedButton.item = {link = 'item:20'}
cachedButton.scripts.OnEnter(cachedButton)
assert(tooltipLines[1] == 'Cached bank item - may be outdated')

-- Missing or failing live data is an empty live list, not a cached-tab fallback.
equalIDs(bank:GetVisibleTabIDs(true, 3, characterCachedAndLive, snapshot), {})
liveTabs[1] = nil
equalIDs(bank:GetVisibleTabIDs(true, characterBank, characterCachedAndLive, snapshot), {})
print('bank view filtering regression tests passed')
