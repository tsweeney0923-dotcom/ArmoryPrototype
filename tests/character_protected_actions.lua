local combat,enabled=true,true
local frames,secureCount={},0
local function region(kind,parent,template)
 local r={kind=kind,parent=parent,template=template,scripts={},events={},shown=false}
 function r:RegisterEvent(event) self.events[event]=true end
 function r:SetScript(name,callback) self.scripts[name]=callback end
 function r:SetSize() assert(self.template~='SecureActionButtonTemplate' or not combat) end
 function r:SetPoint() assert(self.template~='SecureActionButtonTemplate' or not combat) end
 function r:SetAttribute() assert(not combat,'protected attributes changed in combat') end
 function r:CreateTexture() return region('Texture',self) end
 function r:Show() self.shown=true end
 function r:Hide() self.shown=false end
 function r:IsShown() return self.shown end
 return setmetatable(r,{__index=function() return function() end end})
end
CreateFrame=function(kind,_,parent,template)
 if template=='SecureActionButtonTemplate' then
  assert(not combat,'secure equipment button created in combat')
  secureCount=secureCount+1
 end
 local r=region(kind,parent,template)
 frames[#frames+1]=r
 return r
end
UIParent=region('Frame')
UISpecialFrames={}
SlashCmdList={}
ArmoryPrototypeDB={}
InCombatLockdown=function() return combat end
local ns={
 slots={{1,'Head',1}}, rows={},
 ModuleManager={IsEnabled=function() return enabled end},
 Text=function(parent) return region('FontString',parent) end,
 Button=function(parent) return region('Button',parent) end,
 EnableWindowFocus=function() end, Backdrop=function() end,
 Refresh=function() end,
}
local oldPrint=print
print=function() end
loadfile('Character/CharacterSheet.lua')('ArmoryPrototype',ns)
local watcher=frames[1]
ns.Build()
ns.Build()
assert(not ns.panel and secureCount==0,'combat must defer the entire initial build')
watcher.scripts.OnEvent(watcher,'PLAYER_REGEN_ENABLED')
assert(not ns.panel,'an event while still in combat must not build')
combat=false
watcher.scripts.OnEvent(watcher,'PLAYER_REGEN_ENABLED')
assert(ns.panel and secureCount==3,'combat exit must build the sheet exactly once')
watcher.scripts.OnEvent(watcher,'PLAYER_REGEN_ENABLED')
ns.Build()
assert(secureCount==3,'repeated reconciliation must not duplicate secure buttons')

local hooks={}
ToggleCharacter=function() end
hooksecurefunc=function(name,fn) assert(name=='ToggleCharacter');hooks[#hooks+1]=fn end
CharacterFrame=region('Frame')
CharacterFrame:Show()
ns.A=region('Frame')
loadfile('Core/Events.lua')('ArmoryPrototype',ns)
ns.InstallCharacterHotkeyHook()
ns.InstallCharacterHotkeyHook()
assert(#hooks==1,'repeated initialization must not install duplicate hooks')
combat=true
hooks[1]('PaperDollFrame')
assert(CharacterFrame:IsShown() and not ns.panel:IsShown(),
 'combat must leave both native and Armory frame visibility unchanged')
combat=false
enabled=false
hooks[1]('PaperDollFrame')
assert(CharacterFrame:IsShown() and not ns.panel:IsShown(),'disabled module must not replace the native sheet')
enabled=true
hooks[1]('PaperDollFrame')
assert(not CharacterFrame:IsShown() and ns.panel:IsShown(),'normal out-of-combat opening must remain functional')

local first=secureCount
ns.panel=nil
combat=true
ns.Build()
enabled=false
combat=false
watcher.scripts.OnEvent(watcher,'PLAYER_REGEN_ENABLED')
assert(not ns.panel and secureCount==first,'a deferred build must not run after the module is disabled')
print=oldPrint
print('Character protected-action tests passed.')
