local locked=false
InCombatLockdown=function() return locked end
issecretvalue=function() return false end
GetTime=function() return 2 end
UIParent={}
local casts={}
local secondaryQueries=0
UnitCastingInfo=function(unit)
    if unit~='player' then secondaryQueries=secondaryQueries+1; error('secondary cast queried') end
    if casts.player=='cast' then return 'Player spell',nil,123,1000,10000,nil,nil,false end
end
UnitChannelInfo=function(unit)
    if unit~='player' then secondaryQueries=secondaryQueries+1; error('secondary channel queried') end
    if casts.player=='channel' then return 'Player channel',nil,123,1000,10000,nil,false end
end
C_Timer={After=function() end}

local frames={}
local function frame(kind,name,parent)
    local f={kind=kind,name=name,parent=parent,events={},scripts={},shown=true,alpha=1}
    function f:RegisterEvent(event) self.events[event]=true end
    function f:RegisterUnitEvent(event) self.events[event]=true end
    function f:UnregisterEvent(event) self.events[event]=nil end
    function f:IsEventRegistered(event) return self.events[event] or false end
    function f:SetScript(key,value) self.scripts[key]=value end
    function f:GetAlpha() return self.alpha end
    function f:SetAlpha(value) self.alpha=value end
    function f:IsShown() return self.shown end
    function f:Show() self.shown=true end
    function f:Hide() self.shown=false end
    function f:SetPoint() end
    function f:SetMovable() end
    function f:SetClampedToScreen() end
    function f:SetSize() end
    function f:SetScale() end
    function f:SetAllPoints() end
    function f:SetColorTexture() end
    function f:SetStatusBarTexture() end
    function f:SetStatusBarColor() end
    function f:SetMinMaxValues() end
    function f:SetValue() end
    function f:SetText() end
    function f:SetTexture() end
    function f:CreateTexture() return frame('texture',nil,self) end
    function f:CreateFontString() return frame('font',nil,self) end
    frames[#frames+1]=f
    return f
end
CreateFrame=frame

local nativeEvents={
    'UNIT_SPELLCAST_START','UNIT_SPELLCAST_STOP','UNIT_SPELLCAST_INTERRUPTED',
    'UNIT_SPELLCAST_CHANNEL_START','UNIT_SPELLCAST_CHANNEL_STOP',
    'UNIT_SPELLCAST_EMPOWER_START','UNIT_SPELLCAST_EMPOWER_STOP',
}
local function native(name)
    local f=frame('native',name)
    for _,event in ipairs(nativeEvents) do f.events[event]=true end
    for _,method in ipairs({'Show','Hide','SetAlpha','SetSize','SetScale','SetPoint',
        'RegisterEvent','RegisterUnitEvent','UnregisterEvent'}) do
        f[method]=function() error('Armory changed native '..name..' via '..method) end
    end
    return f
end
local function signature(f)
    local names={}
    for event in pairs(f.events) do names[#names+1]=event end
    table.sort(names)
    return table.concat(names,'|')
end
local function load(ns,path) assert(loadfile(path))('ArmoryPrototype',ns) end
local function start(enabled)
    frames={}
    locked=false
    casts={}
    ArmoryPrototypeDB={modules={CastBars=enabled},castBars={
        target={width=333},focus={width=444},
    }}
    PlayerCastingBarFrame=frame('native','player')
    PlayerCastingBarFrame.events.UNIT_SPELLCAST_START=true
    TargetFrameSpellBar=native('target')
    FocusFrameSpellBar=native('focus')
    local ns={}
    load(ns,'Core/ModuleManager.lua')
    load(ns,'Modules/CastBars/CastBarDiagnostics.lua')
    load(ns,'Modules/CastBars/CastBarBlizzard.lua')
    load(ns,'Modules/CastBars/CastBarManager.lua')
    load(ns,'Modules/CastBars/CastBar.lua')
    local moduleEvents,bridgeEvents,managerEvents=frames[4],frames[5],frames[6]
    return ns,moduleEvents,bridgeEvents,managerEvents
end

local ns,moduleEvents,bridgeEvents,managerEvents=start(true)
local m=ns.CastBars
local targetEvents,focusEvents=signature(TargetFrameSpellBar),signature(FocusFrameSpellBar)
assert(not ns.CastBarDiagnostics.enabled)
ns.CastBarDiagnostics:Start()
bridgeEvents.scripts.OnEvent(bridgeEvents,'PLAYER_LOGIN')
managerEvents.scripts.OnEvent(managerEvents,'PLAYER_LOGIN')
assert(m.frames.player and not m.frames.target and not m.frames.focus)
assert(PlayerCastingBarFrame.events.UNIT_SPELLCAST_START and PlayerCastingBarFrame.alpha==0)
local playerFrame=m.frames.player
m:Initialize()
assert(m.frames.player==playerFrame, 'repeated initialization created another player bar')

casts.player='cast'
managerEvents.scripts.OnEvent(managerEvents,'UNIT_SPELLCAST_START','player')
assert(playerFrame:IsShown() and playerFrame.cast and not playerFrame.cast.channel)
casts.player='channel'
managerEvents.scripts.OnEvent(managerEvents,'UNIT_SPELLCAST_CHANNEL_START','player')
assert(playerFrame:IsShown() and playerFrame.cast.channel)

for _,combat in ipairs({false,true}) do
    locked=combat
    for _,unit in ipairs({'target','focus'}) do
        for _,event in ipairs({'UNIT_SPELLCAST_START','UNIT_SPELLCAST_CHANNEL_START',
            'UNIT_SPELLCAST_EMPOWER_START','UNIT_SPELLCAST_INTERRUPTED',
            'UNIT_SPELLCAST_CHANNEL_STOP','UNIT_SPELLCAST_EMPOWER_STOP'}) do
            managerEvents.scripts.OnEvent(managerEvents,event,unit)
            assert((unit=='target' and TargetFrameSpellBar or FocusFrameSpellBar).events[event],
                'native event registration lost')
        end
    end
    managerEvents.scripts.OnEvent(managerEvents,'PLAYER_TARGET_CHANGED')
    managerEvents.scripts.OnEvent(managerEvents,'PLAYER_FOCUS_CHANGED')
    m:UpdateBlizzard('target','restricted')
    m:RestoreBlizzard('focus')
    assert(not m.frames.target and not m.frames.focus)
end
assert(secondaryQueries==0)
assert(signature(TargetFrameSpellBar)==targetEvents and signature(FocusFrameSpellBar)==focusEvents)
local foundNative=false
for _,entry in ipairs(ns.CastBarDiagnostics.entries) do
    if entry.unit=='target' and entry.mode=='native' and entry.classification=='native' then
        foundNative=true
    end
end
assert(foundNative, 'diagnostics did not identify native ownership')
managerEvents.scripts.OnEvent(managerEvents,'UNIT_SPELLCAST_CHANNEL_STOP','focus')
assert(ns.CastBarDiagnostics.modes.focus=='native', 'native channel stop changed diagnostic mode')

local messages={}
local oldPrint=print
print=function(message) messages[#messages+1]=message end
assert(not m:SetOption('target','width',500))
assert(not m:SetOption('focus','enabled',false))
assert(not m:ResetAppearanceUnit('target'))
print=oldPrint
assert(#messages==3 and messages[1]:find('customization is unavailable',1,true))
assert(ArmoryPrototypeDB.castBars.target.width==333 and ArmoryPrototypeDB.castBars.focus.width==444)
ns.ModuleManager:ApplyProfilePreferences({CastBars=false})
assert(ns.ModuleManager.pendingReconcile and ns.ModuleManager:IsEnabled('CastBars'))
locked=false
moduleEvents.scripts.OnEvent(moduleEvents,'PLAYER_REGEN_ENABLED')
bridgeEvents.scripts.OnEvent(bridgeEvents,'PLAYER_REGEN_ENABLED')
managerEvents.scripts.OnEvent(managerEvents,'PLAYER_REGEN_ENABLED')
assert(not ns.ModuleManager:IsEnabled('CastBars') and not playerFrame:IsShown())
assert(signature(TargetFrameSpellBar)==targetEvents and signature(FocusFrameSpellBar)==focusEvents)

assert(PlayerCastingBarFrame.events.UNIT_SPELLCAST_START)
assert(PlayerCastingBarFrame.alpha==1)
ns.ModuleManager:ApplyProfilePreferences({CastBars=true})
assert(ns.ModuleManager:IsEnabled('CastBars') and playerFrame:IsShown())
assert(PlayerCastingBarFrame.events.UNIT_SPELLCAST_START and PlayerCastingBarFrame.alpha==0)
assert(signature(TargetFrameSpellBar)==targetEvents and signature(FocusFrameSpellBar)==focusEvents)

UnitGUID=function() return 'test-character' end
load(ns,'Core/ProfileManager.lua')
local profiles=ns.ProfileManager:Initialize().profiles
profiles.NativeOff={settings={modules={CastBars=false}}}
profiles.NativeOn={settings={modules={CastBars=true}}}
assert(ns.ProfileManager:ApplyProfile('NativeOff'))
assert(not ns.ModuleManager:IsEnabled('CastBars') and not playerFrame:IsShown())
assert(ns.ProfileManager:ApplyProfile('NativeOn'))
assert(ns.ModuleManager:IsEnabled('CastBars') and playerFrame:IsShown())
assert(signature(TargetFrameSpellBar)==targetEvents and signature(FocusFrameSpellBar)==focusEvents)

assert(m:SetOption('player','enabled',false))
assert(PlayerCastingBarFrame.alpha==1 and not playerFrame:IsShown(),
    'disabling the player bar must immediately restore Blizzard')
assert(m:SetOption('player','enabled',true))
assert(PlayerCastingBarFrame.alpha==0 and playerFrame:IsShown(),
    'enabling the player bar must immediately restore Armory ownership')
local setAlpha=PlayerCastingBarFrame.SetAlpha
PlayerCastingBarFrame.SetAlpha=function() error('simulated alpha failure') end
assert(not m:RestoreBlizzard('player') and m.BlizzardBridge.owned,
    'failed restoration must remain owned and report failure')
assert(not m:Initialize(),'initialization must report ownership failure')
PlayerCastingBarFrame.SetAlpha=setAlpha
assert(m:RestoreBlizzard('player') and PlayerCastingBarFrame.alpha==1)
PlayerCastingBarFrame.SetAlpha=function(self,value)
    self.alpha=value
    error('simulated partial suppression failure')
end
assert(not m.BlizzardBridge:Acquire() and m.BlizzardBridge.owned,
    'a failed acquisition must retain the original alpha for restoration')
PlayerCastingBarFrame.SetAlpha=setAlpha
assert(m:RestoreBlizzard('player') and PlayerCastingBarFrame.alpha==1)
assert(m:SyncBlizzardOwnership('retry') and PlayerCastingBarFrame.alpha==0)

PlayerCastingBarFrame.SetAlpha=function() end
assert(not m:RestoreBlizzard('player') and m.BlizzardBridge.owned and PlayerCastingBarFrame.alpha==0,
    'a successful setter that does not restore alpha must not release ownership')
PlayerCastingBarFrame.SetAlpha=setAlpha
assert(m:RestoreBlizzard('player') and PlayerCastingBarFrame.alpha==1)
PlayerCastingBarFrame.SetAlpha=function() end
assert(not m.BlizzardBridge:Acquire() and m.BlizzardBridge.owned and PlayerCastingBarFrame.alpha==1,
    'a successful setter that does not suppress alpha must not report acquisition')
PlayerCastingBarFrame.SetAlpha=setAlpha
assert(m:RestoreBlizzard('player') and m:SyncBlizzardOwnership('retry-silent-setter'))

local originalCastingInfo=UnitCastingInfo
local restricted={}
issecretvalue=function(value) return value==restricted end
UnitCastingInfo=function() return restricted end
locked=true
managerEvents.scripts.OnEvent(managerEvents,'UNIT_SPELLCAST_START','player')
assert(PlayerCastingBarFrame.alpha==0 and ns.CastBarDiagnostics.getPending(),
    'restricted combat fallback must defer native restoration')
assert(playerFrame:IsShown() and playerFrame.cast==nil,
    'restricted combat data should retain the last safe presentation without advancing progress')
local requested,deferred=false,false
for _,entry in ipairs(ns.CastBarDiagnostics.entries) do
    requested=requested or entry.kind=='restore-request'
    deferred=deferred or entry.kind=='restore-deferred'
end
assert(requested and deferred, 'diagnostics must distinguish requested and deferred restoration')
locked=false
managerEvents.scripts.OnEvent(managerEvents,'PLAYER_REGEN_ENABLED')
assert(PlayerCastingBarFrame.alpha==1 and not playerFrame:IsShown(),
    'restricted data must restore the native bar after combat')
assert(not ns.CastBarDiagnostics.getPending(), 'verified restoration must clear stale pending state')
issecretvalue=function() return false end
UnitCastingInfo=originalCastingInfo
assert(m:SyncBlizzardOwnership('restricted-cleared') and PlayerCastingBarFrame.alpha==0)
local originalSecret=issecretvalue
issecretvalue=nil
assert(not m:RefreshUnit('player') and m.BlizzardBridge.owned and not playerFrame:IsShown(),
    'missing secret-value detection must not claim verified native restoration')
issecretvalue=originalSecret
assert(m:RestoreBlizzard('player') and PlayerCastingBarFrame.alpha==1)
assert(m:SyncBlizzardOwnership('secret-check-restored') and PlayerCastingBarFrame.alpha==0)

local off,_,offBridge,offManager=start(false)
offBridge.scripts.OnEvent(offBridge,'PLAYER_LOGIN')
offManager.scripts.OnEvent(offManager,'PLAYER_LOGIN')
assert(not off.CastBars.frames or not off.CastBars.frames.player)
assert(PlayerCastingBarFrame.events.UNIT_SPELLCAST_START)
assert(signature(TargetFrameSpellBar)==targetEvents and signature(FocusFrameSpellBar)==focusEvents)
casts.player='cast'
assert(off.ModuleManager:SetEnabled('CastBars',true))
assert(off.CastBars.frames.player and off.CastBars.frames.player:IsShown(),
    'enabling after an initially disabled reload must initialize the player bar')
assert(signature(TargetFrameSpellBar)==targetEvents and signature(FocusFrameSpellBar)==focusEvents)
print('Cast bar native-first tests passed')
