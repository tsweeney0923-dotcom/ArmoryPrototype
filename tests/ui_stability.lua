local saved = {}
ArmoryPrototypeDB = saved
InCombatLockdown = function() return false end
issecretvalue = function(value) return value == 'secret-duration' end

-- GCD adapter: include GCD and preserve the duration object.
local gcdCalls = {}
local cooldownSet = {}
local button = {
    slotID = 7,
    cooldown = {
        SetHideCountdownNumbers = function(_, value)
            assert(value == false)
        end,
        SetCooldownFromDurationObject = function(_, duration, clearIfZero)
            cooldownSet.duration = duration
            cooldownSet.clearIfZero = clearIfZero
        end,
    },
    GetAttribute = function(_, key) return key == 'action' and 7 or nil end,
}
C_ActionBar = {
    GetActionCooldownDuration = function(slot, ignoreGCD)
        gcdCalls[#gcdCalls + 1] = {slot = slot, ignoreGCD = ignoreGCD}
        return {duration = 1.5}
    end,
}
local ns = {}
ns.ActionBars = {
    frames = {frame = {buttons = {button}}},
    UpdateAllButtons = function() end,
}
hooksecurefunc = function(object, method, callback)
    if type(object) == 'table' and type(method) == 'string' then
        local original = object[method]
        object[method] = function(...)
            local results = {pcall(original, ...)}
            callback(...)
            if results[1] then return unpack(results, 2) end
        end
    end
end
CreateFrame = function()
    local frame = {}
    function frame:RegisterEvent() end
    function frame:SetScript() end
    return frame
end
loadfile('Modules/ActionBars/ArmoryCooldownNumbers.lua')('ArmoryPrototype', ns)
ns.ActionBars.UpdateAllButtons()
assert(gcdCalls[1].slot == 7 and gcdCalls[1].ignoreGCD == false)
assert(cooldownSet.duration.duration == 1.5 and cooldownSet.clearIfZero == true)

-- Secret timing may still live inside a valid DurationObject; pass the object directly.
gcdCalls = {}
cooldownSet = {}
C_ActionBar.GetActionCooldownDuration = function(slot, ignoreGCD)
    gcdCalls[#gcdCalls + 1] = {slot = slot, ignoreGCD = ignoreGCD}
    return 'secret-duration'
end
ns.ActionBars.UpdateAllButtons()
assert(#gcdCalls == 1)
assert(cooldownSet.duration == 'secret-duration')
assert(cooldownSet.clearIfZero == true)

-- Game Menu: native pooled buttons keep their anchors and native height.
local nativeHeight = 300
local nativeAnchorsChanged = 0
local optionButton = {
    GetText = function() return 'OPTIONS' end,
    GetBottom = function() return 100 end,
    GetPoint = function() return nil end,
    ClearAllPoints = function() nativeAnchorsChanged = nativeAnchorsChanged + 1 end,
    SetPoint = function() nativeAnchorsChanged = nativeAnchorsChanged + 1 end,
}
local gameMenu = {
    buttonPool = {
        EnumerateActive = function()
            local returned = false
            return function()
                if returned then return nil end
                returned = true
                return optionButton
            end
        end,
    },
    GetHeight = function() return nativeHeight end,
    SetHeight = function(_, height) nativeHeight = height end,
    IsShown = function() return true end,
    HookScript = function() end,
    Layout = function() end,
}
GameMenuFrame = gameMenu
LOGOUT, LOG_OUT, EXIT_GAME, RETURN_TO_GAME = nil, nil, nil, nil
UIParent = {}
C_Timer = {After = function(_, callback) callback() end}
CreateFrame = function(_, name)
    local frame = {
        GetPoint = function() return nil end,
        ClearAllPoints = function() end,
        SetPoint = function() end,
        SetSize = function() end,
        SetText = function() end,
        GetBottom = function() return 100 end,
        CreateTexture = function() return {SetAllPoints=function()end,SetTexture=function()end,SetBlendMode=function()end,SetAlpha=function()end} end,
        SetScript = function() end,
        RegisterEvent = function() end,
        Hide = function() end,
        Show = function() end,
        IsProtected = function() return false end,
    }
    return frame
end
hooksecurefunc = function() end
ns = {GetSetting = function() return true end}
loadfile('UI/GameMenuButton.lua')('ArmoryPrototype', ns)
ns.BuildGameMenuButton()
assert(nativeAnchorsChanged == 0)
assert(nativeHeight == 300)

-- Cast Manager: restricted values restore native fallback and module OFF releases bridge.
local castEvents = {}
CreateFrame = function()
    return {
        RegisterEvent = function(_, event) castEvents[#castEvents + 1] = event end,
        SetScript = function() end,
    }
end
InCombatLockdown = function() return false end
UnitCastingInfo = function() return 'secret', nil, nil, nil, nil, nil, nil, false end
UnitChannelInfo = function() return nil end
ArmoryPrototypeDB = {castBars = {player = {enabled = true}, target = {enabled = true}, focus = {enabled = true}}}
issecretvalue = function(value) return value == 'secret' end
ns = {
    ModuleManager = {IsEnabled = function(_, id) return id ~= 'CastBars' end},
}
loadfile('Modules/CastBars/CastBarManager.lua')('ArmoryPrototype', ns)
local cast = ns.CastBars
local bridgeCalls = {release = 0, releaseSecondary = 0, acquire = 0}
cast.BlizzardBridge = {
    Release = function() bridgeCalls.release = bridgeCalls.release + 1 return true end,
    ReleaseSecondary = function() bridgeCalls.releaseSecondary = bridgeCalls.releaseSecondary + 1 return true end,
    Acquire = function() bridgeCalls.acquire = bridgeCalls.acquire + 1 return true end,
    SyncSecondary = function() return true end,
}
local _, reason = cast:ReadCast('target')
assert(reason == 'restricted')
cast:SyncBlizzardOwnership()
assert(bridgeCalls.release == 1 and bridgeCalls.releaseSecondary == 1)

local registered = {}
for _, event in ipairs(castEvents) do registered[event] = true end
assert(registered.UNIT_SPELLCAST_EMPOWER_START)
assert(registered.UNIT_SPELLCAST_INTERRUPTIBLE)
assert(registered.UNIT_SPELLCAST_NOT_INTERRUPTIBLE)

-- Focused source guards for the newly confirmed Retail defects.
local actionSource = assert(io.open('Modules/ActionBars/ActionBars.lua', 'rb')):read('*a')
assert(actionSource:match("EDIT_MODE_LAYOUTS_UPDATED"))
assert(not actionSource:match("EDIT_MODE_ENTER"))
assert(not actionSource:match("EDIT_MODE_EXIT"))
assert(actionSource:match("UpdateButtonVisual%(button%)"))

-- Target/focus native bars are hidden while Armory owns them and restored
-- with their original alpha and shown state on fallback.
local targetNative = {
    alpha = 0.75,
    shown = true,
    GetAlpha = function(self) return self.alpha end,
    SetAlpha = function(self, value) self.alpha = value end,
    IsShown = function(self) return self.shown end,
    Hide = function(self) self.shown = false end,
    Show = function(self) self.shown = true end,
}
local focusNative = {
    alpha = 1,
    shown = true,
    GetAlpha = function(self) return self.alpha end,
    SetAlpha = function(self, value) self.alpha = value end,
    IsShown = function(self) return self.shown end,
    Hide = function(self) self.shown = false end,
    Show = function(self) self.shown = true end,
}
_G = _G or {}
_G.TargetFrameSpellBar = targetNative
_G.FocusFrameSpellBar = focusNative
CreateFrame = function()
    return {
        RegisterEvent = function() end,
        SetScript = function() end,
    }
end
ns = {
    ModuleManager = {IsEnabled = function() return true end},
    CastBars = {GetSettings = function() return {enabled=true} end},
}
loadfile('Modules/CastBars/CastBarBlizzard.lua')('ArmoryPrototype', ns)
local secondaryBridge = ns.CastBars.BlizzardBridge
assert(secondaryBridge:SyncSecondary('target', true))
assert(targetNative.alpha == 0 and not targetNative.shown)
assert(secondaryBridge:SyncSecondary('target', false))
assert(targetNative.alpha == 0.75 and targetNative.shown)
assert(secondaryBridge:SyncSecondary('focus', true))
assert(focusNative.alpha == 0 and not focusNative.shown)
assert(secondaryBridge:SyncSecondary('focus', false))
assert(focusNative.alpha == 1 and focusNative.shown)

-- Character equipment controls forward to verified native slot buttons.
local characterSource = assert(io.open('Character/CharacterSheet.lua', 'rb')):read('*a')
assert(characterSource:match("SecureActionButtonTemplate"))
assert(characterSource:match("CharacterMainHandSlot"))
assert(characterSource:match("CharacterSecondaryHandSlot"))
assert(characterSource:match("clickbutton"))
assert(not characterSource:match("PreClick"))
assert(characterSource:match("PLAYER_REGEN_ENABLED"))
assert(characterSource:match("PLAYER_EQUIPMENT_CHANGED"))
assert(not characterSource:match("UseInventoryItem"))

-- Protected equipment buttons must match their icons without anchoring to textures.
local frames = {}
local function makeRegion(kind, parent, template)
    local region = {kind = kind, parent = parent, template = template, scripts = {}}
    function region:SetSize(width, height) self.width, self.height = width, height end
    function region:SetPoint(point, relative, relativePoint, x, y)
        if type(relative) == 'number' then
            relative, relativePoint, x, y = self.parent, point, relative, relativePoint
        end
        if self.template == 'SecureActionButtonTemplate' then
            assert(relative.kind == 'Frame', 'protected button anchored to a non-frame')
        end
        self.point = {point, relative, relativePoint, x, y}
    end
    function region:SetAllPoints(relative)
        if self.template == 'SecureActionButtonTemplate' then
            assert(relative and relative.kind == 'Frame', 'protected button anchored to a non-frame')
        end
    end
    function region:CreateTexture() return makeRegion('Texture', self) end
    function region:SetScript(name, callback) self.scripts[name] = callback end
    function region:SetAttribute(name, value) self[name] = value end
    return setmetatable(region, {__index = function() return function() end end})
end
CreateFrame = function(kind, _, parent, template)
    local frame = makeRegion(kind, parent, template)
    if template == 'SecureActionButtonTemplate' then frames[#frames + 1] = frame end
    return frame
end
UIParent = makeRegion('Frame')
UISpecialFrames = {}
ArmoryPrototypeDB = {}
GameTooltip = {
    SetOwner = function() end,
    SetInventoryItem = function(self, unit, slot) self.unit, self.slot = unit, slot end,
    Show = function() end,
    Hide = function() end,
}
_G.CharacterHeadSlot = {}
_G.CharacterMainHandSlot = {}
_G.CharacterSecondaryHandSlot = {}
ns = {
    slots = {},
    rows = {},
    Text = function(parent) return makeRegion('FontString', parent) end,
    Button = function(parent) return makeRegion('Button', parent) end,
    EnableWindowFocus = function() end,
    Backdrop = function() end,
}
for i = 1, 8 do ns.slots[i] = {1, 'Head', 1} end
ns.slots[9] = {2, 'Head', 1}
loadfile('Character/CharacterSheet.lua')('ArmoryPrototype', ns)
ns.Build()
assert(#frames == 11)
for i, hit in ipairs(frames) do
    local equipment = ns.panel.equipment[i]
    local icon = equipment.icon
    assert(hit.width == icon.width and hit.height == icon.height)
    for j = 1, 5 do assert(hit.point[j] == icon.point[j], 'equipment hitbox differs from icon') end
    assert(hit.type == 'click')
    assert(hit.clickbutton == _G[({[1]='CharacterHeadSlot',[16]='CharacterMainHandSlot',[17]='CharacterSecondaryHandSlot'})[equipment.slot]])
    hit.scripts.OnEnter(hit)
    assert(GameTooltip.unit == 'player' and GameTooltip.slot == equipment.slot)
    assert(hit.scripts.OnLeave)
end

print('UI stability focused tests passed.')
