local namespace = {}
local frames = {}
local inCombat = false

ArmoryPrototypeDB = {}
InCombatLockdown = function() return inCombat end
UnitGUID = function() return 'character' end
UnitName = function() return 'character' end
GetRealmName = function() return 'realm' end
SlashCmdList = {}
STANDARD_TEXT_FONT = 'font'

local methods = {}
local function widget(parent)
    local frame = setmetatable({parent = parent, scale = 1, points = {}, scripts = {},
        width = 100, height = 30, shown = true}, {__index = methods})
    frames[#frames + 1] = frame
    return frame
end
function methods:GetEffectiveScale()
    return self.scale * (self.parent and self.parent:GetEffectiveScale() or 1)
end
function methods:GetScale() return self.scale end
function methods:SetScale(scale) self.scale = scale end
function methods:GetCenter()
    if self.root then return 600, 400 end
    local point = self.points[1]
    if not point then return nil end
    local parent = point[2] == 'UIParent' and UIParent or point[2] or UIParent
    local x, y = parent:GetCenter()
    local parentScale, scale = parent:GetEffectiveScale(), self:GetEffectiveScale()
    return x * parentScale / scale + (point[4] or 0),
        y * parentScale / scale + (point[5] or 0)
end
function methods:GetPoint(index) return unpack(self.points[index or 1] or {}) end
function methods:GetNumPoints() return #self.points end
function methods:ClearAllPoints()
    assert(not inCombat, 'protected position changed during combat')
    self.points = {}
end
function methods:SetPoint(point, relative, relativePoint, x, y)
    assert(not inCombat, 'protected position changed during combat')
    self.points[#self.points + 1] = {point, relative or UIParent, relativePoint or point, x or 0, y or 0}
end
function methods:RegisterEvent(event) self.events = self.events or {}; self.events[event] = true end
function methods:UnregisterEvent(event) self.events[event] = nil end
function methods:SetScript(name, callback) self.scripts[name] = callback end
function methods:HookScript(name, callback)
    local previous = self.scripts[name]
    self.scripts[name] = function(...)
        if previous then previous(...) end
        callback(...)
    end
end
function methods:GetWidth() return self.width end
function methods:GetHeight() return self.height end
function methods:SetSize(w, h) self.width, self.height = w, h end
function methods:SetWidth(w) self.width = w end
function methods:SetHeight(h) self.height = h end
function methods:SetShown(shown) self.shown = shown end
function methods:IsShown() return self.shown end
function methods:Show() self.shown = true end
function methods:Hide() self.shown = false end
function methods:IsMovable() return true end
function methods:IsProtected() return self.protected == true end
function methods:SetUserPlaced(value) self.userPlaced = value end
function methods:StartMoving() end
function methods:StopMovingOrSizing() end
function methods:CreateTexture() return widget(self) end
function methods:CreateFontString() return widget(self) end
function methods:GetFrameLevel() return self.frameLevel or 1 end
function methods:SetText(text) self.text = text end
function methods:GetStringHeight() return 14 end
function methods:SetAllPoints() end
function methods:SetColorTexture() end
function methods:SetTextColor() end
function methods:SetParent(parent) self.parent = parent end
function methods:GetParent() return self.parent end
function methods:SetJustifyH() end
function methods:Enable() self.enabled = true end
function methods:Disable() self.enabled = false end
function methods:SetFont() end
function methods:SetFrameStrata() end
function methods:SetFrameLevel(level) self.frameLevel = level end
function methods:SetMovable() end
function methods:SetClampedToScreen() end
function methods:EnableMouse() end
function methods:RegisterForDrag() end
function methods:RegisterForClicks() end
function methods:SetTexture(texture) self.texture = texture end
function methods:SetAttribute(key, value)
    assert(not (inCombat and self.protected), 'protected attribute changed during combat')
    self.attributes = self.attributes or {}; self.attributes[key] = value
end
function methods:GetAttribute(key) return self.attributes and self.attributes[key] end

UIParent = widget()
UIParent.root = true
UIParent.scale = .8
UIParent:SetSize(1200, 800)
CreateFrame = function(_, _, parent, template)
    local frame = widget(parent)
    if template == 'SecureActionButtonTemplate' then
        frame.protected = true
        parent.protected = true
    end
    return frame
end

local function load(path)
    local chunk, err = loadfile(path)
    assert(chunk, err)
    chunk('ArmoryPrototype', namespace)
end
local function near(actual, expected)
    assert(actual and math.abs(actual - expected) < .00001,
        ('expected %.5f, got %s'):format(expected, tostring(actual)))
end
local function center(frame)
    local x, y = frame:GetCenter()
    local scale = frame:GetEffectiveScale()
    return x * scale, y * scale
end
local function fire(event)
    for _, frame in ipairs(frames) do
        if frame.events and frame.events[event] and frame.scripts.OnEvent then
            frame.scripts.OnEvent(frame, event)
        end
    end
end

load('Core/LayoutManager.lua')
load('Core/ProfileManager.lua')
namespace.GetSetting = function(key) if key == 'theme' then return 'modernarmory' end end
namespace.ApplyBorder = function() end
load('Core/ThemeManager.lua')
load('Core/UI/SettingsControls.lua')
load('UI/LayoutEditor.lua')
local manager, profiles, editor = namespace.LayoutManager, namespace.ProfileManager, namespace.LayoutEditor
load('Modules/UtilityBar/ClassificationData.lua')
load('Modules/UtilityBar/Classification.lua')
load('Modules/UtilityBar/UtilityBar.lua')
namespace.UtilityBar:Discover()
namespace.UtilityBar:GetConfig().showEmpty=true
assert(namespace.UtilityBar:Refresh())
local utility = manager.frames.UtilityBar
assert(utility and utility.protected, 'the real Utility Bar root must be registered with LayoutManager')

local function bar(id, scale, x, y)
    local frame = widget(UIParent)
    frame:SetScale(scale)
    frame:SetPoint('CENTER', UIParent, 'CENTER', x, y)
    assert(manager:Register(id, frame))
    return frame
end
local first = bar('ActionBar1', .75, 12, 24)
local second = bar('ActionBar2', 1.25, -40, 80)
local micro = bar('BlizzardMicroMenu', 1, 200, -100)
local settings = bar('Settings', 1, 0, 0)
first.protected, second.protected = true, true
local defaultFirstX, defaultFirstY = center(first)
local defaultSecondX, defaultSecondY = center(second)

assert(profiles:CreateProfile('Layout A'))
assert(profiles:CreateProfile('Layout B'))
assert(profiles:SelectAndApplyCharacterProfile('Layout A'))
assert(manager:ApplySavedPositions(ArmoryPrototypeDB.layouts))
editor:Open()
local normalWidth = UIParent:GetWidth()
UIParent:SetWidth(480)
editor:Refresh()
assert(editor.controlBar:GetWidth() == 464 and editor.controlBar:GetHeight() > 74
    and editor.controlBar.gridBtn.points[1][1] == 'BOTTOMLEFT'
    and editor.controlBar.snapBtn.points[1][1] == 'LEFT',
    'narrow Layout Editor toolbars must wrap controls without shrinking switches')
local gridBefore = manager:GetGridSettings().show
editor.controlBar.gridBtn.scripts.OnClick()
assert(manager:GetGridSettings().show ~= gridBefore
    and editor.controlBar.gridBtn.checked == manager:GetGridSettings().show)
editor.controlBar.gridBtn.scripts.OnClick()
UIParent:SetWidth(normalWidth)
editor:Refresh()
assert(editor.controlBar:GetHeight() == 74)
assert(editor.active)
local applyButton,cancelButton
for _,frame in ipairs(frames) do
    if frame.parent==editor.controlBar and frame.label then
        if frame.label.text=='Apply Moves' then applyButton=frame end
        if frame.label.text=='Cancel' then cancelButton=frame end
    end
end
assert(settings:IsShown() and editor.overlays.Settings:IsShown())
assert(applyButton and cancelButton and editor.controlBar:GetFrameLevel()>editor.overlays.Settings:GetFrameLevel()
    and applyButton:GetFrameLevel()>editor.overlays.Settings:GetFrameLevel()
    and cancelButton:GetFrameLevel()>editor.overlays.Settings:GetFrameLevel(),
    'the Settings overlay must stay below the editor controls')

local overlay = editor.overlays.ActionBar1
overlay.scripts.OnDragStart(overlay)
overlay:ClearAllPoints()
overlay:SetPoint('CENTER', UIParent, 'CENTER', 220, -60)
overlay.scripts.OnDragStop(overlay)
overlay = editor.overlays.ActionBar2
overlay.scripts.OnDragStart(overlay)
overlay:ClearAllPoints()
overlay:SetPoint('CENTER', UIParent, 'CENTER', -90, 35)
overlay.scripts.OnDragStop(overlay)
overlay = editor.overlays.BlizzardMicroMenu
overlay.scripts.OnDragStart(overlay)
overlay:ClearAllPoints()
overlay:SetPoint('CENTER', UIParent, 'CENTER', 250, -120)
overlay.scripts.OnDragStop(overlay)
overlay = editor.overlays.UtilityBar
overlay.scripts.OnDragStart(overlay)
overlay:ClearAllPoints()
overlay:SetPoint('CENTER', UIParent, 'CENTER', 135, -95)
overlay.scripts.OnDragStop(overlay)
local selectedX, selectedY = center(first)
local secondX, secondY = center(second)
local microX, microY = center(micro)
local utilityX, utilityY = center(utility)
profiles:Initialize().characters.Other = {profile = 'Layout A', specProfiles = {}}
assert(profiles:IsSharedProfile('Layout A'))
applyButton.scripts.OnClick(applyButton)
assert(not editor.active)
near(ArmoryPrototypeDB.layouts.ActionBar1[4], 220)
near(ArmoryPrototypeDB.layouts.ActionBar1[5], -60)
near(profiles:GetProfileSettings('Layout A').layouts.ActionBar1[4], 220)
near(profiles:GetProfileSettings('Layout A').layouts.ActionBar1[5], -60)
near(ArmoryPrototypeDB.layouts.ActionBar2[4], -90)
near(ArmoryPrototypeDB.layouts.ActionBar2[5], 35)
near(ArmoryPrototypeDB.layouts.BlizzardMicroMenu[4], 250)
near(ArmoryPrototypeDB.layouts.BlizzardMicroMenu[5], -120)
near(profiles:GetProfileSettings('Layout A').layouts.UtilityBar[4], 135)
near(profiles:GetProfileSettings('Layout A').layouts.UtilityBar[5], -95)

-- A frame registered after Apply must use the newly committed positions.
local late = bar('ActionBar1', .75, 12, 24)
local x, y = center(late)
near(x, selectedX); near(y, selectedY)
manager:Register('ActionBar1', first)
local reloadedUtility = bar('UtilityBar', 1, 0, -190)
x, y = center(reloadedUtility)
near(x, utilityX); near(y, utilityY)
manager:Register('UtilityBar', utility)

assert(profiles:SelectAndApplyCharacterProfile('Layout B'))
assert(profiles:SelectAndApplyCharacterProfile('Layout A'))
x, y = center(first)
near(x, selectedX); near(y, selectedY)
x, y = center(second)
near(x, secondX); near(y, secondY)
x, y = center(micro)
near(x, microX); near(y, microY)
x, y = center(utility)
near(x, utilityX); near(y, utilityY)
near(first:GetScale(), .75); near(second:GetScale(), 1.25)
assert(first:IsShown() and second:IsShown())
assert(profiles:SelectAndApplyCharacterProfile('Default'))
x, y = center(first)
near(x, defaultFirstX); near(y, defaultFirstY)
x, y = center(second)
near(x, defaultSecondX); near(y, defaultSecondY)
local before = profiles:GetProfileSettings('Default')
editor:Open()
assert(not editor.active)
assert(profiles:GetProfileSettings('Default').layouts == before.layouts)
assert(profiles:SelectAndApplyCharacterProfile('Layout A'))

editor:Open()
overlay = editor.overlays.ActionBar1
overlay.scripts.OnDragStart(overlay)
overlay:ClearAllPoints()
overlay:SetPoint('CENTER', UIParent, 'CENTER', -25, 50)
overlay.scripts.OnDragStop(overlay)
overlay = editor.overlays.UtilityBar
overlay.scripts.OnDragStart(overlay)
overlay:ClearAllPoints()
overlay:SetPoint('CENTER', UIParent, 'CENTER', 30, 70)
overlay.scripts.OnDragStop(overlay)
cancelButton.scripts.OnClick(cancelButton)
x, y = center(first)
near(x, selectedX); near(y, selectedY)
near(ArmoryPrototypeDB.layouts.ActionBar1[4], 220)
x, y = center(utility)
near(x, utilityX); near(y, utilityY)

-- Exercise the real Edit Mode integration, including a combat-delayed exit.
EditModeManagerFrame = widget(UIParent)
EditModeManagerFrame.shown = false
function EditModeManagerFrame:IsInitialized() return true end
local statusMain, statusSecondary = widget(UIParent), widget(UIParent)
statusMain.system, statusMain.systemIndex = 2, 1
statusSecondary.system, statusSecondary.systemIndex = 2, 2
statusSecondary:SetScale(1.25)
statusMain:SetPoint('CENTER', UIParent, 'CENTER', 30, 40)
statusSecondary:SetPoint('CENTER', UIParent, 'CENTER', -25, 70)
function statusMain:IsInitialized() return true end
function statusSecondary:IsInitialized() return true end
function statusMain:ApplySystemAnchor()
    self:ClearAllPoints()
    self:SetPoint('CENTER', UIParent, 'CENTER', 30, 40)
end
function statusSecondary:ApplySystemAnchor()
    self:ClearAllPoints()
    self:SetPoint('CENTER', UIParent, 'CENTER', -25, 70)
end
MainStatusTrackingBarContainer, SecondaryStatusTrackingBarContainer = statusMain, statusSecondary
function EditModeManagerFrame:GetRegisteredSystemFrame(system, index)
    if system == 1 then return micro end
    if system == 2 and index == 1 then return statusMain end
    if system == 2 and index == 2 then return statusSecondary end
end
Enum = {EditModeSystem = {MicroMenu = 1, StatusTrackingBar = 2},
    EditModeStatusTrackingBarSystemIndices = {StatusTrackingBar1 = 1, StatusTrackingBar2 = 2}}
MicroMenuContainer = micro
micro.system = 1
function micro:IsInitialized() return true end
function micro:ApplySystemAnchor()
    self:ClearAllPoints()
    self:SetPoint('CENTER', UIParent, 'CENTER', 10, 15)
end
local count = #frames
load('Core/BlizzardLayoutIntegration.lua')
local integration = frames[count + 1]
integration.scripts.OnEvent(integration, 'PLAYER_LOGIN')
assert(EditModeManagerFrame.scripts.OnShow and EditModeManagerFrame.scripts.OnHide)
assert(manager.frames.BlizzardXPReputationBars == statusMain)
assert(manager.followers.BlizzardXPReputationBars.frame == statusSecondary)
local mainX, mainY = center(statusMain)
local followerX, followerY = center(statusSecondary)
local deltaX, deltaY = followerX - mainX, followerY - mainY
assert(manager:Begin())
statusMain:ClearAllPoints()
statusMain:SetPoint('CENTER', UIParent, 'CENTER', 230, 140)
assert(manager:Preview('BlizzardXPReputationBars'))
mainX, mainY = center(statusMain)
followerX, followerY = center(statusSecondary)
near(followerX - mainX, deltaX); near(followerY - mainY, deltaY)
assert(manager:Cancel())
mainX, mainY = center(statusMain)
followerX, followerY = center(statusSecondary)
near(followerX - mainX, deltaX); near(followerY - mainY, deltaY)
ArmoryPrototypeDB.layouts.BlizzardXPReputationBars = {'CENTER', 'UIParent', 'CENTER', 180, 90}
local statusProfile = profiles:GetProfileSettings('Layout A')
statusProfile.layouts.BlizzardXPReputationBars = {'CENTER', 'UIParent', 'CENTER', 180, 90}
assert(profiles:UpdateProfileSettings('Layout A', statusProfile))
assert(manager:ApplySavedPositions(ArmoryPrototypeDB.layouts))
mainX, mainY = center(statusMain)
followerX, followerY = center(statusSecondary)
near(followerX - mainX, deltaX); near(followerY - mainY, deltaY)
statusMain:Hide()
statusSecondary:Show()
followerX, followerY = center(statusSecondary)
near(followerX - mainX, deltaX); near(followerY - mainY, deltaY)
statusMain:Show()
EditModeManagerFrame.shown = true
EditModeManagerFrame.scripts.OnShow(EditModeManagerFrame)
local point = {micro:GetPoint()}
near(point[4], 10); near(point[5], 15)
assert(profiles:SelectAndApplyCharacterProfile('Layout B'))
assert(profiles:SelectAndApplyCharacterProfile('Layout A'))
x, y = center(first)
near(x, selectedX); near(y, selectedY)
EditModeManagerFrame.shown = false
EditModeManagerFrame.scripts.OnHide(EditModeManagerFrame)
inCombat = true
integration.scripts.OnUpdate(integration, .3)
point = {micro:GetPoint()}
near(point[4], 10); near(point[5], 15)
inCombat = false
integration.scripts.OnUpdate(integration, .3)
x, y = center(first)
near(x, selectedX); near(y, selectedY)
x, y = center(second)
near(x, secondX); near(y, secondY)
x, y = center(micro)
near(x, microX); near(y, microY)
near(first:GetScale(), .75); near(second:GetScale(), 1.25)
assert(first:IsShown() and second:IsShown())
assert(manager.defaultPositions.BlizzardMicroMenu[1][4] == 10)

inCombat = true
editor:Open()
assert(not editor.active)
local lockedX, lockedY = center(statusSecondary)
assert(manager:ApplySavedPositions({
    ActionBar1 = {'CENTER', 'UIParent', 'CENTER', 100, 50},
    ActionBar2 = {'CENTER', 'UIParent', 'CENTER', -20, -30},
    BlizzardMicroMenu = ArmoryPrototypeDB.layouts.BlizzardMicroMenu,
    BlizzardXPReputationBars = ArmoryPrototypeDB.layouts.BlizzardXPReputationBars,
}) == false)
followerX, followerY = center(statusSecondary)
near(followerX, lockedX); near(followerY, lockedY)
inCombat = false
fire('PLAYER_REGEN_ENABLED')
point = {first:GetPoint()}
near(point[4], 100); near(point[5], 50)
point = {second:GetPoint()}
near(point[4], -20); near(point[5], -30)
x, y = center(micro)
near(x, microX); near(y, microY)
mainX, mainY = center(statusMain)
followerX, followerY = center(statusSecondary)
near(followerX - mainX, deltaX); near(followerY - mainY, deltaY)

-- A Default baseline must remain authoritative when Edit Mode closes, even
-- when a legacy global layout is retained for compatibility.
EditModeManagerFrame.shown = true
EditModeManagerFrame.scripts.OnShow(EditModeManagerFrame)
assert(not manager:ApplySavedPositions({}))
EditModeManagerFrame.shown = false
EditModeManagerFrame.scripts.OnHide(EditModeManagerFrame)
integration.scripts.OnUpdate(integration, .3)
x, y = center(first)
near(x, defaultFirstX); near(y, defaultFirstY)
point = {micro:GetPoint()}
near(point[4], 10); near(point[5], 15)
point = {statusMain:GetPoint()}
near(point[4], 30); near(point[5], 40)
point = {statusSecondary:GetPoint()}
near(point[4], -25); near(point[5], 70)
near(ArmoryPrototypeDB.layouts.ActionBar1[4], 220)

-- A fresh Lua namespace represents a reload; saved values must restore on registration.
namespace = {}
load('Core/LayoutManager.lua')
manager = namespace.LayoutManager
first = bar('ActionBar1', .75, 12, 24)
second = bar('ActionBar2', 1.25, -40, 80)
micro = bar('BlizzardMicroMenu', 1, 200, -100)
local reloadedMain, reloadedSecondary = widget(UIParent), widget(UIParent)
reloadedSecondary:SetScale(1.25)
reloadedMain:SetPoint('CENTER', UIParent, 'CENTER', 30, 40)
reloadedSecondary:SetPoint('CENTER', UIParent, 'CENTER', -25, 70)
assert(manager:RegisterFollower('BlizzardXPReputationBars', reloadedMain, reloadedSecondary))
assert(manager:Register('BlizzardXPReputationBars', reloadedMain))
local reloadedX, reloadedY = center(reloadedMain)
local reloadedFollowerX, reloadedFollowerY = center(reloadedSecondary)
near(reloadedFollowerX - reloadedX, deltaX); near(reloadedFollowerY - reloadedY, deltaY)
point = {reloadedMain:GetPoint()}
near(point[4], 180); near(point[5], 90)
x, y = center(first)
near(x, selectedX); near(y, selectedY)
x, y = center(second)
near(x, secondX); near(y, secondY)
x, y = center(micro)
near(x, microX); near(y, microY)

print('Layout persistence tests passed.')
