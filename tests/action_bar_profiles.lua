local ns, frames = {}, {}
local combat = false
ArmoryPrototypeDB = {
    modules = {ActionBars = true, Bags = false},
    actionBars = {
        hideBlizzardBars = false,
        userDisabledBlizzHide = true,
        bars = {
            [1] = {enabled = true, buttons = 12, perRow = 12, spacing = 4, scale = 1},
            [2] = {enabled = false, buttons = 12, perRow = 12, spacing = 4, scale = 1},
            [3] = {enabled = true, buttons = 12, perRow = 6, spacing = 4, scale = 1},
        },
        stanceBar = {enabled = true, perRow = 10, spacing = 4, scale = 1},
        unknownPreference = 'preserve',
    },
}
InCombatLockdown = function() return combat end
UnitGUID = function() return 'character' end
UnitName = function() return 'character' end
GetRealmName = function() return 'realm' end
GetNumShapeshiftForms = function() return 0 end
GetBindingKey = function() return nil end
hooksecurefunc = function(object, method, callback)
    local original = object[method]
    object[method] = function(...)
        original(...)
        callback(...)
    end
end

local methods = {}
local function frame(parent, name)
    local f = setmetatable({parent = parent, name = name, shown = true, scale = 1,
        points = {}, scripts = {}, attributes = {}, events = {}}, {__index = methods})
    frames[#frames + 1] = f
    return f
end
function methods:RegisterEvent(event) self.events[event] = true end
function methods:SetScript(name, callback) self.scripts[name] = callback end
function methods:HookScript(name, callback)
    local previous = self.scripts[name]
    self.scripts[name] = function(...)
        if previous then previous(...) end
        callback(...)
    end
end
function methods:GetName() return self.name end
function methods:GetParent() return self.parent end
function methods:SetParent(parent)
    assert(not combat, 'native bar parent changed in combat')
    self.parent = parent
end
function methods:SetSize(w, h) self.width, self.height = w, h end
function methods:SetScale(value) self.scale = value end
function methods:GetEffectiveScale() return self.scale end
function methods:GetCenter() return self.x or 0, self.y or 0 end
function methods:GetNumPoints() return #self.points end
function methods:GetPoint(index) return unpack(self.points[index or 1] or {}) end
function methods:ClearAllPoints()
    assert(not combat, 'protected anchor changed in combat')
    self.points = {}
end
function methods:SetPoint(...)
    assert(not combat, 'protected anchor changed in combat')
    local point = {...}
    self.points[#self.points + 1] = point
    self.x, self.y = point[4] or 0, point[5] or 0
end
function methods:SetShown(value)
    assert(not combat, 'protected visibility changed in combat')
    self.shown = value
end
function methods:IsShown() return self.shown end
function methods:IsVisible()
    return self.shown and (not self.parent or not self.parent.IsVisible or self.parent:IsVisible())
end
function methods:Show() self:SetShown(true) end
function methods:Hide() self:SetShown(false) end
function methods:SetAttribute(key, value) self.attributes[key] = value end
function methods:GetAttribute(key) return self.attributes[key] end
function methods:ClearBindings() self.bound = {} end
function methods:SetBindingClick(_, key, button) self.bound[key] = button end
function methods:SetFrameRef() end
function methods:RegisterForClicks(...) self.clicks = {...} end
function methods:RegisterForDrag(...) self.drags = {...} end
function methods:SetFrameStrata() end
function methods:SetMovable() end
function methods:SetClampedToScreen() end
function methods:SetAllPoints() end
function methods:SetColorTexture() end
function methods:SetTexture() end
function methods:SetTexCoord() end
function methods:SetVertexColor() end
function methods:SetText() end
function methods:SetTextColor() end
function methods:SetJustifyH() end
function methods:SetPushedTexture() end
function methods:SetHideCountdownNumbers() end
function methods:SetCountdownFont() end
function methods:Clear() end
function methods:CreateTexture() return frame(self) end
function methods:CreateFontString() return frame(self) end
UIParent = frame()
CreateFrame = function(_, name, parent, template)
    local f = frame(parent, name)
    f.template = template
    return f
end
local function executeSecure(f, body, newstate)
    local fn = assert(loadstring('return function(self,newstate)\n' .. body .. '\nend'))()
    return fn(f, newstate)
end
RegisterStateDriver = function(f, state, conditions)
    f.drivers = f.drivers or {}
    f.drivers[state] = conditions
    if state == 'visibility' then
        f:SetShown(not conditions:find('show; hide', 1, true))
    elseif state == 'page' then
        f:SetAttribute('state-page', 1)
    elseif state == 'armorymode' then
        f:SetAttribute('state-armorymode', 'custom')
        executeSecure(f, f:GetAttribute('_onstate-armorymode'), 'custom')
    end
end
UnregisterStateDriver = function(f, state) f.drivers[state] = nil end
SecureHandlerExecute = function(f, body) return executeSecure(f, body) end
SecureHandlerWrapScript = function(button, script, header, body)
    assert(script == 'OnClick' and header.template == 'SecureHandlerStateTemplate')
    button.clickWrapper = body
end
MainActionBar = frame(UIParent, 'MainActionBar')
MainActionBar.x, MainActionBar.y, MainActionBar.scale = 400, 100, .8
MultiBarBottomRight = frame(UIParent, 'MultiBarBottomRight')
MultiBarBottomRight.x, MultiBarBottomRight.y = -150, 70

local function load(path)
    local chunk, err = loadfile(path)
    assert(chunk, err)
    chunk('ArmoryPrototype', ns)
end
local function fire(event)
    for _, f in ipairs(frames) do
        if f.events[event] and f.scripts.OnEvent then f.scripts.OnEvent(f, event) end
    end
end
load('Core/ModuleManager.lua')
load('Core/LayoutManager.lua')
load('Core/ProfileManager.lua')
load('Modules/ActionBars/ActionBars.lua')
local pm, bars, layout = ns.ProfileManager, ns.ActionBars, ns.LayoutManager
local wrapScript = SecureHandlerWrapScript
SecureHandlerWrapScript = nil
assert(not bars:BuildBar(1) and not bars.frames[1] and MainActionBar:GetParent() == UIParent,
    'missing secure mouse handling must leave the Blizzard bar available')
assert(not bars:Initialize() and not bars:Refresh(),
    'initialization and refresh must report unavailable secure mouse handling')
assert(not bars:SetOption(1, 'enabled', true),
    'enabling an action bar must report unavailable secure mouse handling')
SecureHandlerWrapScript = wrapScript
bars:Initialize()
assert(bars.frames[1] and bars.frames[1]:IsShown())
assert(not bars.frames[2] and bars.frames[3]:IsShown())
assert(MainActionBar:GetParent().name == 'ArmoryPrototypeNativeActionBarOwner')
MainActionBar:Show()
assert(not MainActionBar:IsVisible())
combat = true
assert(not bars:ApplyBlizzardBarVisibility())
combat = false
assert(bars:ApplyBlizzardBarVisibility())
assert(not MainActionBar:IsVisible())

do
    local button, other = bars.frames[1].buttons[1], bars.frames[3].buttons[1]
    assert(button.template == 'SecureActionButtonTemplate')
    assert(button.clicks[1] == 'AnyUp' and button.clicks[2] == 'AnyDown')
    assert(button.drags[1] == 'LeftButton' and button.drags[2] == 'RightButton')
    assert(not button.scripts.OnClick and button:GetAttribute('type') == 'action')
    assert(button.scripts.OnDragStart and button.scripts.OnReceiveDrag)

    local slots, cursor = {}, nil
    local locked, modified, copy, restricted = false, false, false, false
    local pickups, placements, lastPickup, lastPlacement = 0, 0
    Settings = {GetValue = function(key) assert(key == 'lockActionBars'); return locked end}
    IsModifiedClick = function(key) assert(key == 'PICKUPACTION'); return modified end
    IsAnyIconSelectorPopupFrameShown = function() return copy end
    GetCursorInfo = function()
        if cursor then
            return cursor.kind, cursor.id, nil, cursor.kind == 'spell' and cursor.id or nil
        end
    end
    PickupAction = function(slot, ignoreRemoval)
        assert(not combat)
        pickups, lastPickup = pickups + 1, slot
        if ignoreRemoval then cursor = slots[slot] else cursor, slots[slot] = slots[slot], cursor end
    end
    PlaceAction = function(slot)
        assert(not combat)
        placements, lastPlacement = placements + 1, slot
        cursor, slots[slot] = slots[slot], cursor
    end
    C_ActionBar = {SpellMatchesActionSpellTypeRestriction = function(spellID, slot)
        assert(spellID == cursor.id and type(slot) == 'number')
        return not restricted
    end}

    local spell = {kind = 'spell', id = 100}
    local item = {kind = 'item', id = 200}
    local macro = {kind = 'macro', id = 300}
    local wrapper = assert(loadstring('return function(self,button,down)\n' .. button.clickWrapper .. '\nend'))()
    local activations = 0
    local function click(mouse, down, useKeyDown)
        local routed = wrapper(button, mouse, down) or mouse
        local configured = button:GetAttribute('useOnKeyDown')
        if configured == nil then configured = useKeyDown end
        if (down and configured) or (not down and not configured) then
            assert(routed == 'LeftButton' or routed == 'RightButton')
            activations = activations + 1
        end
    end
    locked, modified, slots[1] = true, true, spell
    click('LeftButton', true, true)
    button.scripts.OnDragStart(button)
    assert(activations == 0 and cursor == spell and slots[1] == nil,
        'shift-dragging a locked bar must pick up the action without using it on mouse-down')
    button.scripts.OnReceiveDrag(button)
    assert(cursor == nil and slots[1] == spell)
    locked, modified = false, false
    click('LeftButton', true, true)
    button.scripts.OnDragStart(button)
    assert(activations == 0 and cursor == spell and slots[1] == nil,
        'dragging an unlocked bar must not activate on mouse-down')
    button.scripts.OnReceiveDrag(button)
    assert(cursor == nil and slots[1] == spell)
    click('LeftButton', true, true)
    click('LeftButton', false, true)
    assert(activations == 1, 'a normal mouse click must still activate on release')
    click('RightButton', true, true)
    assert(activations == 1, 'right mouse-down must not activate before a possible drag')
    click('RightButton', false, true)
    assert(activations == 2, 'right-click actions must still activate on release')
    click('ArmoryKeybind', true, true)
    click('ArmoryKeybind', false, true)
    assert(activations == 3, 'modified keybinds must still activate on key-down when configured')
    click('ArmoryKeybind', true, false)
    click('ArmoryKeybind', false, false)
    assert(activations == 4, 'keybinds must still honor the key-up configuration')
    local flash, flashes = button.armoryPressFlash, 0
    local show = flash.Show
    flash.Show = function(self) flashes = flashes + 1; return show(self) end
    button.scripts.PreClick(button, 'ArmoryKeybind', false)
    assert(flashes == 1, 'keybind visual feedback must remain available')
    flash.Show = show
    combat = true
    click('ArmoryKeybind', true, true)
    click('LeftButton', true, true)
    click('LeftButton', false, true)
    assert(activations == 6, 'combat must preserve keybind and mouse click timing')
    combat, locked, modified, slots[1] = false, false, false, nil
    cursor = spell
    button.scripts.OnReceiveDrag(button)
    assert(slots[1] == spell and cursor == nil and lastPlacement == 1)
    cursor = item
    button.scripts.OnReceiveDrag(button)
    assert(slots[1] == item and cursor == spell)
    other.scripts.OnReceiveDrag(other)
    assert(slots[49] == spell and cursor == nil)
    slots[2] = macro
    button.scripts.OnDragStart(button)
    assert(slots[1] == nil and cursor == item and lastPickup == 1)
    local destination = bars.frames[1].buttons[2]
    destination.scripts.OnReceiveDrag(destination)
    assert(slots[2] == item and cursor == macro)
    button.scripts.OnReceiveDrag(button)
    assert(slots[1] == macro and cursor == nil)

    locked = true
    local before = pickups
    button.scripts.OnDragStart(button)
    assert(pickups == before and slots[1] == macro and cursor == nil)
    cursor = item
    button.scripts.OnReceiveDrag(button)
    assert(slots[1] == item and cursor == macro)
    button.scripts.OnReceiveDrag(button)
    assert(slots[1] == macro and cursor == item)
    cursor = nil
    modified = true
    button.scripts.OnDragStart(button)
    assert(pickups == before + 1 and slots[1] == nil and cursor == macro)
    button.scripts.OnReceiveDrag(button)
    assert(slots[1] == macro and cursor == nil)
    copy = true
    button.scripts.OnDragStart(button)
    assert(slots[1] == macro and cursor == macro)
    cursor, copy, locked = nil, false, false

    button:SetAttribute('action', 61)
    slots[61] = item
    button.scripts.OnDragStart(button)
    assert(lastPickup == 61 and cursor == item and slots[1] == macro)
    button.scripts.OnReceiveDrag(button)
    assert(lastPlacement == 61 and slots[61] == item and cursor == nil)
    button:SetAttribute('action', 1)
    cursor, restricted = spell, true
    before = placements
    button.scripts.OnReceiveDrag(button)
    assert(placements == before and cursor == spell and slots[1] == macro)
    restricted, combat = false, true
    local pickupBefore, placementBefore = pickups, placements
    button.scripts.OnDragStart(button)
    button.scripts.OnReceiveDrag(button)
    assert(pickups == pickupBefore and placements == placementBefore)
    assert(cursor == spell and slots[1] == macro)
    combat = false
    button.scripts.OnReceiveDrag(button)
    assert(slots[1] == spell and cursor == macro)
    cursor = nil

    for _, kind in ipairs({'mount', 'toy'}) do
        local payload = {kind = kind, id = 400}
        cursor = payload
        button.scripts.OnReceiveDrag(button)
        assert(slots[1] == payload and cursor == spell)
        cursor, slots[1] = nil, spell
    end
    before = placements
    button.scripts.OnReceiveDrag(button)
    assert(placements == before)

    local updates = 0
    local oldUpdate = bars.UpdateAllButtons
    bars.UpdateAllButtons = function(self) updates = updates + 1; return oldUpdate(self) end
    fire('ACTIONBAR_SLOT_CHANGED')
    assert(updates == 1)
    bars.UpdateAllButtons = oldUpdate
end

-- A stale live configuration must not become Default's visibility baseline.
assert(bars:SetOption(2, 'enabled', true))
assert(bars:SetOption(1, 'enabled', false))
assert(bars:SetHideBlizzardBars(true))
local blizzardShows = 0
local oldShow = MainActionBar.Show
MainActionBar.Show = function(self)
    blizzardShows = blizzardShows + 1
    oldShow(self)
end
assert(pm:SelectAndApplyCharacterProfile('Default'))
assert(bars.frames[1] and bars.frames[1]:IsShown())
for index = 2, bars.BAR_COUNT do
    assert(not bars:GetBarConfig(index).enabled)
    assert(not bars.frames[index] or not bars.frames[index]:IsShown())
end
assert(blizzardShows == 0 and not MainActionBar:IsVisible())
assert(select(4, bars.frames[1]:GetPoint()) == 320)
assert(select(5, bars.frames[1]:GetPoint()) == 80)
assert(bars:SetHideBlizzardBars(false))

assert(pm:DuplicateProfile('Default', 'Copy'))
local baseline = pm:GetProfileSettings('Copy')
assert(baseline.actionBars.bars[1].enabled)
assert(baseline.modules.ActionBars and baseline.modules.Bags)
assert(next(baseline.layouts) == nil)
for index = 2, bars.BAR_COUNT do
    local bar = baseline.actionBars.bars[index]
    assert(bar.enabled == false and bar.buttons == 12 and bar.perRow == 12)
end
assert(baseline.actionBars.bars[1].buttons == 12)
for id, module in pairs(ns.ModuleManager.modules) do
    if module.implemented then assert(baseline.modules[id] == true) end
end
assert(pm:CreateProfile('New'))
local newProfile = pm:GetProfileSettings('New')
assert(next(newProfile.layouts) == nil)
for index = 1, bars.BAR_COUNT do
    local bar = newProfile.actionBars.bars[index]
    assert(bar.enabled == (index == 1) and bar.buttons == 12
        and bar.perRow == 12 and bar.spacing == 4 and bar.scale == 1)
end
assert(pm:SelectAndApplyCharacterProfile('Copy'))
assert(ns.ModuleManager:IsEnabled('ActionBars'))
assert(bars.frames[1]:IsShown() and not bars.frames[3]:IsShown())
assert(ns.ModuleManager:IsEnabled('Bags'))
assert(bars:GetBarConfig(2).enabled == false)
assert(bars:GetStanceConfig().enabled == true)
assert(ArmoryPrototypeDB.actionBars.userDisabledBlizzHide == true)
assert(ArmoryPrototypeDB.actionBars.unknownPreference == 'preserve')
assert(not pm:SaveCurrentToProfile('Default', true))

local historical = pm:GetProfileSettings('Copy')
historical.modules = {ActionBars = true, Bags = false}
historical.actionBars = {
    hideBlizzardBars = true, userDisabledBlizzHide = false,
    bars = {[1] = {enabled = true, perRow = 6}, [2] = {enabled = false},
        [3] = {enabled = true, perRow = 6}},
    stanceBar = {enabled = true},
}
historical.layouts = {
    ActionBar1 = {'CENTER', 'UIParent', 'CENTER', 120, 45},
    ActionBar3 = {'CENTER', 'UIParent', 'CENTER', -20, 85},
}
assert(pm:UpdateProfileSettings('Copy', historical))
assert(pm:SelectAndApplyCharacterProfile('Copy'))
assert(ns.ModuleManager:IsEnabled('ActionBars'))
assert(not ns.ModuleManager:IsEnabled('Bags'))
assert(bars.frames[1]:IsShown() and bars.frames[3]:IsShown())
assert(not bars.frames[2]:IsShown() and not bars:GetBarConfig(2).enabled)
assert(bars:GetStanceConfig().enabled)
assert(bars:GetBarConfig(1).perRow == 6)
assert(ArmoryPrototypeDB.actionBars.userDisabledBlizzHide == true)
assert(ArmoryPrototypeDB.actionBars.unknownPreference == 'preserve')
assert(select(4, bars.frames[1]:GetPoint()) == 120)
assert(select(4, bars.frames[3]:GetPoint()) == -20)

ns.ModuleManager:BeginChanges()
assert(ns.ModuleManager:SetPendingEnabled('Bags', true))
assert(ns.ModuleManager:ApplyPending())
assert(ns.ModuleManager:IsEnabled('Bags'))
assert(ns.ModuleManager:IsPreferenceEnabled('Bags') and not ns.ModuleManager:NeedsReload())
assert(pm:GetProfileSettings('Copy').modules.Bags == true)
assert(pm:GetProfileSettings('Copy').modules.ActionBars == true)
ns.ModuleManager:BeginChanges()
assert(ns.ModuleManager:SetPendingEnabled('Bags', false))
assert(ns.ModuleManager:ApplyPending())

assert(bars:SetHideBlizzardBars(true))
assert(not MainActionBar:IsVisible())
assert(pm:DuplicateProfile('Copy', 'Disabled'))
local disabled = pm:GetProfileSettings('Disabled')
assert(disabled.actionBars.bars[1].perRow == 6)
assert(disabled.actionBars.bars[3].enabled)
assert(disabled.layouts.ActionBar1[4] == 120)
disabled.modules.ActionBars = false
assert(pm:UpdateProfileSettings('Disabled', disabled))
assert(pm:SelectAndApplyCharacterProfile('Disabled'))
assert(not bars.frames[1]:IsShown() and not bars.frames[3]:IsShown())
assert(MainActionBar:IsVisible())
assert(pm:SelectAndApplyCharacterProfile('Copy'))
assert(ns.ModuleManager:IsEnabled('ActionBars'))
assert(bars.frames[1]:IsShown() and bars.frames[3]:IsShown())
assert(not MainActionBar:IsVisible())

assert(pm:SelectAndApplyCharacterProfile('Default'))
assert(ns.ModuleManager:IsEnabled('ActionBars'))
assert(ns.ModuleManager:IsEnabled('Bags'))
assert(bars.frames[1]:IsShown() and not bars.frames[3]:IsShown())
assert(not bars:GetBarConfig(2).enabled)
assert(select(4, bars.frames[1]:GetPoint()) == 320)
assert(select(5, bars.frames[1]:GetPoint()) == 80)
assert(select(4, bars.frames[3]:GetPoint()) == -150)

combat = true
assert(not pm:SelectAndApplyCharacterProfile('Copy'))
assert(pm:GetCharacterData().profile == 'Default')
assert(bars.frames[1]:IsShown() and not bars.frames[3]:IsShown())
combat = false
fire('PLAYER_REGEN_ENABLED')
assert(pm:GetCharacterData().profile == 'Copy')
assert(select(4, bars.frames[1]:GetPoint()) == 120)
assert(bars.frames[1]:IsShown())

-- A saved profile is authoritative even if the global layout belongs to an older assignment.
ArmoryPrototypeDB.layouts = {
    ActionBar1 = {'CENTER', 'UIParent', 'CENTER', 999, 999},
}
ns, frames = {}, {}
load('Core/ModuleManager.lua')
load('Core/LayoutManager.lua')
load('Core/ProfileManager.lua')
load('Modules/ActionBars/ActionBars.lua')
pm, bars, layout = ns.ProfileManager, ns.ActionBars, ns.LayoutManager
bars:Initialize()
assert(select(4, bars.frames[1]:GetPoint()) == 999)
fire('PLAYER_ENTERING_WORLD')
assert(pm:GetActiveProfileName() == 'Copy')
assert(select(4, bars.frames[1]:GetPoint()) == 120)
assert(select(4, bars.frames[3]:GetPoint()) == -20)
assert(ArmoryPrototypeDB.layouts.ActionBar1[4] == 120)
assert(bars.frames[1]:IsShown() and bars.frames[3]:IsShown())
assert(not bars:GetBarConfig(2).enabled)
assert(not ns.ModuleManager:IsEnabled('Bags'))

-- A later world-entry event must not overwrite live layout edits.
bars.frames[1]:ClearAllPoints()
bars.frames[1]:SetPoint('CENTER', UIParent, 'CENTER', 321, 45)
fire('PLAYER_ENTERING_WORLD')
assert(select(4, bars.frames[1]:GetPoint()) == 321)

-- A reload during combat must defer frame creation and restore the active profile afterwards.
ns, frames = {}, {}
combat = true
load('Core/ModuleManager.lua')
load('Core/LayoutManager.lua')
load('Core/ProfileManager.lua')
load('Modules/ActionBars/ActionBars.lua')
pm, bars = ns.ProfileManager, ns.ActionBars
assert(not bars:Initialize())
fire('PLAYER_ENTERING_WORLD')
assert(not bars.frames[1] and not bars.frames[3])
combat = false
fire('PLAYER_REGEN_ENABLED')
assert(bars.frames[1] and bars.frames[1]:IsShown())
assert(bars.frames[3] and bars.frames[3]:IsShown())
assert(not bars:GetBarConfig(2).enabled)
assert(select(4, bars.frames[1]:GetPoint()) == 120)
assert(select(4, bars.frames[3]:GetPoint()) == -20)

-- Legacy single-bar settings and legacy profile snapshots retain visibility.
ArmoryPrototypeDB.actionBars = {
    enabled = true, buttons = 10, perRow = 10, spacing = 3, scale = 1,
    userDisabledBlizzHide = true, unknownPreference = 'legacy',
}
local legacy = pm:GetProfileSettings('Copy')
legacy.actionBars = {buttons = 8, perRow = 4, spacing = 2, scale = 1}
assert(pm:UpdateProfileSettings('Copy', legacy))
assert(pm:ApplyProfile('Copy'))
assert(bars:GetBarConfig(1).enabled)
assert(bars:GetBarConfig(1).buttons == 8 and bars:GetBarConfig(1).perRow == 4)
assert(ArmoryPrototypeDB.actionBars.unknownPreference == 'legacy')
assert(bars.frames[1]:IsShown())

-- Saving a legacy live configuration updates geometry without replacing
-- historical non-layout fields in a newer snapshot.
ArmoryPrototypeDB.actionBars = {
    enabled = true, buttons = 9, perRow = 3, spacing = 5, scale = 1,
    userDisabledBlizzHide = true,
}
local mixed = pm:GetProfileSettings('Copy')
mixed.actionBars = {bars = {[1] = {enabled = false, buttons = 7, perRow = 7}}}
assert(pm:UpdateProfileSettings('Copy', mixed))
assert(pm:SaveCurrentToProfile('Copy', true))
mixed = pm:GetProfileSettings('Copy')
assert(mixed.actionBars.bars[1].enabled == true)
assert(mixed.actionBars.bars[1].buttons == 9 and mixed.actionBars.bars[1].perRow == 3)

-- A legacy global layout is backed up, but is not applied while Default is active.
ArmoryPrototypeDB.profileSystem.characters.character.profile = 'Default'
ArmoryPrototypeDB.layouts = {
    ActionBar1 = {'CENTER', 'UIParent', 'CENTER', 777, 888},
}
ns, frames = {}, {}
load('Core/ModuleManager.lua')
load('Core/LayoutManager.lua')
load('Core/ProfileManager.lua')
load('Modules/ActionBars/ActionBars.lua')
pm, bars, layout = ns.ProfileManager, ns.ActionBars, ns.LayoutManager
bars:Initialize()
assert(select(4, bars.frames[1]:GetPoint()) == 777)
fire('PLAYER_ENTERING_WORLD')
assert(select(4, bars.frames[1]:GetPoint()) == 320)
assert(ArmoryPrototypeDB.layouts.ActionBar1 == nil)
assert(ArmoryPrototypeDB.profileSystem.legacyDefaultLayoutBackups[1].ActionBar1[4] == 777)
assert(layout.activeSavedPositions.ActionBar1 == nil)
fire('PLAYER_ENTERING_WORLD')
assert(ArmoryPrototypeDB.profileSystem.legacyDefaultLayoutBackups[2] == nil)

-- Specialization switching must not discard the legacy layout either.
ArmoryPrototypeDB.layouts = {
    ActionBar1 = {'CENTER', 'UIParent', 'CENTER', 666, 555},
}
ArmoryPrototypeDB.profileSystem.characters.character.specProfilesEnabled = true
ns, frames = {}, {}
load('Core/ModuleManager.lua')
load('Core/LayoutManager.lua')
load('Core/ProfileManager.lua')
load('Modules/ActionBars/ActionBars.lua')
pm, bars = ns.ProfileManager, ns.ActionBars
bars:Initialize()
fire('PLAYER_ENTERING_WORLD')
assert(select(4, bars.frames[1]:GetPoint()) == 320)
assert(ArmoryPrototypeDB.profileSystem.legacyDefaultLayoutBackups[2].ActionBar1[4] == 666)

ArmoryPrototypeDB.layouts = {
    ActionBar1 = {'CENTER', 'UIParent', 'CENTER', 444, 333},
}
ArmoryPrototypeDB.profileSystem.legacyDefaultLayoutBackups = 'invalid legacy value'
ns, frames = {}, {}
load('Core/ModuleManager.lua')
load('Core/LayoutManager.lua')
load('Core/ProfileManager.lua')
load('Modules/ActionBars/ActionBars.lua')
pm, bars = ns.ProfileManager, ns.ActionBars
bars:Initialize()
fire('PLAYER_ENTERING_WORLD')
assert(select(4, bars.frames[1]:GetPoint()) == 320)
assert(ArmoryPrototypeDB.layouts.ActionBar1[4] == 444)
assert(ArmoryPrototypeDB.profileSystem.legacyDefaultLayoutBackups == 'invalid legacy value')

-- A Default-profile login replaces stale visibility and position overrides.
ArmoryPrototypeDB = {
    modules = {ActionBars = true},
    actionBars = {bars = {
        [1] = {enabled = false}, [2] = {enabled = true},
    }},
    layouts = {ActionBar1 = {'CENTER', 'UIParent', 'CENTER', 777, 888}},
}
ns, frames = {}, {}
MainActionBar = frame(UIParent, 'MainActionBar')
MainActionBar.x, MainActionBar.y, MainActionBar.scale = 400, 100, .8
load('Core/ModuleManager.lua')
load('Core/LayoutManager.lua')
load('Core/ProfileManager.lua')
load('Modules/ActionBars/ActionBars.lua')
pm, bars = ns.ProfileManager, ns.ActionBars
fire('PLAYER_LOGIN')
assert(pm:GetActiveProfileName() == 'Default')
assert(bars.frames[1] and bars.frames[1]:IsShown())
assert(not MainActionBar:IsVisible())
assert(select(4, bars.frames[1]:GetPoint()) == 320)
assert(select(5, bars.frames[1]:GetPoint()) == 80)
for index = 2, bars.BAR_COUNT do
    assert(not bars:GetBarConfig(index).enabled)
    assert(not bars.frames[index] or not bars.frames[index]:IsShown())
end
assert(ArmoryPrototypeDB.profileSystem.legacyDefaultLayoutBackups[1].ActionBar1[4] == 777)

print('Action bar profile tests passed.')
