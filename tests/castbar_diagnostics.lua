local poison=setmetatable({},{
    __tostring=function() error('secret serialized') end,
    __index=function() error('secret indexed') end,
})
issecretvalue=function(value) return rawequal(value,poison) end
local now=100
GetTime=function() return now end
local locked=false
InCombatLockdown=function() return locked end
local casts={}
UnitCastingInfo=function(unit)
    if casts[unit]=='secret' then return poison end
    if casts[unit]=='cast' then return 'Spell',nil,123,1000,4000,nil,nil,false end
end
UnitChannelInfo=function(unit)
    if casts[unit]=='channel' then return 'Channel',nil,123,1000,4000,nil,false end
end
UIParent={}

local function scenario(logEnabled)
    ArmoryPrototypeDB={}
    locked=false
    casts={}
    local timers={}
    C_Timer={After=function(_,callback) timers[#timers+1]=callback end}
    local function flush()
        local pending=timers
        timers={}
        for _,callback in ipairs(pending) do callback() end
    end
    local frames,mutations={},{}
    local function frame(kind,name,parent)
        local f={kind=kind,name=name,parent=parent,shown=true,alpha=1,events={},scripts={}}
        function f:RegisterEvent(event) self.events[event]=true end
        function f:RegisterUnitEvent(event) self.events[event]=true end
        function f:UnregisterEvent(event) self.events[event]=nil end
        function f:IsEventRegistered(event) return self.events[event] or false end
        function f:SetScript(key,value) self.scripts[key]=value end
        function f:GetAlpha() return self.alpha end
        function f:SetAlpha(value) self.alpha=value; mutations[#mutations+1]=(self.name or self.kind)..':alpha:'..value end
        function f:IsShown() return self.shown end
        function f:Show() self.shown=true; mutations[#mutations+1]=(self.name or self.kind)..':show' end
        function f:Hide() self.shown=false; mutations[#mutations+1]=(self.name or self.kind)..':hide' end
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
    PlayerCastingBarFrame=frame('native','player')
    TargetFrameSpellBar=frame('native','target')
    FocusFrameSpellBar=frame('native','focus')
    PlayerCastingBarFrame.events.UNIT_SPELLCAST_START=true
    local moduleOn=true
    local ns={ModuleManager={IsEnabled=function() return moduleOn end}}
    local function load(path) assert(loadfile(path))('ArmoryPrototype',ns) end
    load('Modules/CastBars/CastBarDiagnostics.lua')
    local d=ns.CastBarDiagnostics
    assert(not d.enabled and #d.entries==0)
    load('Modules/CastBars/CastBarBlizzard.lua')
    load('Modules/CastBars/CastBarManager.lua')
    load('Modules/CastBars/CastBar.lua')
    local watcher,manager=frames[4],frames[5]
    local function signature(f)
        local names={}
        for event in pairs(f.events) do names[#names+1]=event end
        table.sort(names)
        return table.concat(names,'|')
    end
    local watcherEvents,managerEvents=signature(watcher),signature(manager)
    local registrations=0
    for _,f in ipairs(frames) do for _ in pairs(f.events) do registrations=registrations+1 end end
    if logEnabled then d:Start() end
    watcher.scripts.OnEvent(watcher,'PLAYER_LOGIN')
    manager.scripts.OnEvent(manager,'PLAYER_LOGIN')
    flush()
    casts.player='cast'
    casts.target='cast'
    manager.scripts.OnEvent(manager,'UNIT_SPELLCAST_START','target')
    TargetFrameSpellBar:SetAlpha(1)
    TargetFrameSpellBar:Show()
    flush()
    casts.focus='channel'
    manager.scripts.OnEvent(manager,'UNIT_SPELLCAST_CHANNEL_START','focus')
    flush()
    assert(ns.CastBars.frames.player:IsShown())
    assert(not ns.CastBars.frames.target and not ns.CastBars.frames.focus)
    casts.player='secret'
    manager.scripts.OnEvent(manager,'UNIT_SPELLCAST_START','player')
    flush()
    locked=true
    manager.scripts.OnEvent(manager,'PLAYER_TARGET_CHANGED')
    flush()
    locked=false
    manager.scripts.OnEvent(manager,'PLAYER_REGEN_ENABLED')
    flush()
    local m=ns.CastBars
    assert(not m.frames.player:IsShown())
    moduleOn=false
    m:SyncBlizzardOwnership('module-reconcile')
    assert(not m.frames.player:IsShown())
    moduleOn=true
    casts.player='cast'
    m:SyncBlizzardOwnership('profile-apply')
    assert(m.frames.player:IsShown())
    local current=0
    for _,f in ipairs(frames) do for _ in pairs(f.events) do current=current+1 end end
    assert(current<=registrations, 'diagnostics registered additional events')
    assert(signature(watcher)==watcherEvents and signature(manager)==managerEvents,
        'diagnostic session changed event registrations')
    return ns,mutations,registrations,manager,flush
end

local plain,plainMutations,plainRegistrations=scenario(false)
assert(#plain.CastBarDiagnostics.entries==0)
local traced,tracedMutations,tracedRegistrations,manager,flush=scenario(true)
assert(plainRegistrations==tracedRegistrations)
assert(table.concat(plainMutations,'|')==table.concat(tracedMutations,'|'),
    'diagnostics changed ownership or rendering mutations')

local d=traced.CastBarDiagnostics
local foundCustom,foundRestricted,foundPending,foundBridge,foundProfile,foundDisabled,foundPost,foundNative=false,false,false,false,false,false,false,false
for _,entry in ipairs(d.entries) do
    if entry.kind=='refresh' and entry.unit=='player' and entry.classification=='custom' and entry.mode=='custom' then foundCustom=true end
    if entry.kind=='refresh' and entry.unit=='player' and entry.classification=='restricted' then foundRestricted=true end
    if entry.pending==true and entry.combat==true then foundPending=true end
    if entry.kind=='bridge' and entry.transition=='acquire' and entry.result==true then foundBridge=true end
    if entry.kind=='sync-request' and entry.transition=='profile-apply' then foundProfile=true end
    if entry.kind=='sync-disabled' and entry.mode=='disabled' then foundDisabled=true end
    if entry.kind=='post-event' and entry.event=='UNIT_SPELLCAST_START'
        and entry.unit=='target' and entry.nativeShown==true and entry.nativeAlpha==1 then foundPost=true end
    if entry.kind=='refresh' and entry.unit=='focus' and entry.classification=='native'
        and entry.mode=='native' and entry.owned==false then foundNative=true end
end
assert(foundCustom and foundRestricted and foundPending and foundBridge and foundProfile and foundDisabled and foundPost and foundNative)

local savedCasting,savedChannel=UnitCastingInfo,UnitChannelInfo
UnitCastingInfo=nil
UnitChannelInfo=nil
manager.scripts.OnEvent(manager,'PLAYER_TARGET_CHANGED')
local foundUnavailable=false
for _,entry in ipairs(d.entries) do
    if entry.kind=='refresh' and entry.classification=='unavailable' then foundUnavailable=true end
end
assert(foundUnavailable)
UnitCastingInfo,UnitChannelInfo=savedCasting,savedChannel

TargetFrameSpellBar.alpha=poison
local oldShown=TargetFrameSpellBar.IsShown
TargetFrameSpellBar.IsShown=function() return poison end
d:BeginEvent('UNIT_SPELLCAST_START',poison)
d:Record(poison,poison,poison,poison,poison,poison)
d:Record('refresh','target','restricted')
d:EndEvent()
local last=d.entries[#d.entries]
assert(last.eventUnit=='<secret>' and last.nativeAlpha=='<secret>' and last.nativeShown=='<secret>')
for _,entry in ipairs(d.entries) do
    for _,value in pairs(entry) do assert(not rawequal(value,poison), 'secret retained') end
end
local oldPrint=print
print=function() end
d:Dump(poison,poison)
d:Dump(#d.entries-2,20)
print=oldPrint
TargetFrameSpellBar.alpha=1
TargetFrameSpellBar.IsShown=oldShown

flush()
d:Start()
for i=1,21 do
    d:BeginEvent('UNIT_SPELLCAST_START','target')
    d:QueueAfterEvent()
    d:EndEvent()
end
assert(d.pendingPost==20 and d.entries[#d.entries].kind=='post-dropped')
d:Stop()
local afterStop=#d.entries
flush()
assert(#d.entries==afterStop, 'stale diagnostic timer recorded after stop')

d:Start()
local firstSequence=d.sequence
for i=1,350 do now=now+.01; d:Record('sample') end
assert(#d.entries==300)
assert(d.entries[1].sequence==firstSequence+51)
assert(d.entries[300].sequence==firstSequence+350)
for i=2,#d.entries do
    assert(d.entries[i].sequence>d.entries[i-1].sequence)
    assert(d.entries[i].time>=d.entries[i-1].time)
end
d:Stop()
local stoppedCount=#d.entries
d:Record('ignored')
assert(not d.enabled and #d.entries==stoppedCount)
print('Cast bar diagnostic tests passed')
