local _,ns=...

local targets={
 {id='BlizzardMicroMenu',global='MicroMenuContainer',system='MicroMenu',
  label='Micro Menu'},
 {id='BlizzardXPReputationBars',global='MainStatusTrackingBarContainer',
  system='StatusTrackingBar',systemIndex='StatusTrackingBar1',
  follower='SecondaryStatusTrackingBarContainer',followerIndex='StatusTrackingBar2',
  label='XP / Reputation Bars'},
}
local events
local onUpdate
local nativeExitPending=false

for _,target in ipairs(targets) do
 ns.LayoutManager.displayNames[target.id]=target.label
 ns.LayoutManager.alwaysShow[target.id]=true
end
-- ObjectiveTrackerFrame is right-managed; its native custom-anchor path reparents it.
ns.LayoutManager.unavailableTargets.BlizzardQuestTracker=
 'Blizzard Quest Tracker cannot be moved safely: native Edit Mode reparents this managed frame.'

local function inCombat()
 return InCombatLockdown and InCombatLockdown()
end

local function warn(target,message)
 if target.warned then return end
 target.warned=true
 print(('Armory Layout: %s is unavailable: %s'):format(target.label,message))
end

local function editModeSystem(target)
 local editModeSystems=Enum and Enum.EditModeSystem
 if not editModeSystems then return nil end
 local system=editModeSystems[target.system]
 if not system then return nil end
 if not target.systemIndex then return system,nil end
 local indices=Enum.EditModeStatusTrackingBarSystemIndices
 local index=indices and indices[target.systemIndex]
 if not index then return nil end
 return system,index
end

local function restoreNativeAnchors()
 if inCombat() then return end
 for _,target in ipairs(targets) do
  local frame=target.frame
  if target.registered and target.followerFrame then
   target.followerFrame:ApplySystemAnchor()
  end
  if target.registered and frame and type(frame.ApplySystemAnchor)=='function' then
   frame:ApplySystemAnchor()
  end
 end
end

local function onNativeEditModeHidden()
 nativeExitPending=true
 if events and onUpdate then events:SetScript('OnUpdate',onUpdate) end
end

local function applyNativeExitPositions()
 for _,target in ipairs(targets) do
  if target.registered then
   ns.LayoutManager:CaptureDefaultPosition(target.id)
  end
 end
 local saved=ns.LayoutManager.activeSavedPositions
  or (ArmoryPrototypeDB and ArmoryPrototypeDB.layouts) or {}
 local onlyIDs
 if not ns.LayoutManager.deferredProfileApply then
  onlyIDs={BlizzardMicroMenu=true,BlizzardXPReputationBars=true}
 end
 ns.LayoutManager.deferredProfileApply=nil
 local applied,message=ns.LayoutManager:ApplySavedPositions(saved,onlyIDs)
 if not applied and message then print(('Armory Layout: %s'):format(message)) end
end

local function installEditModeHooks(editMode)
 if editMode==targets.hookedManager then return end
 targets.hookedManager=editMode
 editMode:HookScript('OnShow',function()
  if ns.LayoutEditor and ns.LayoutEditor.active then
   ns.LayoutEditor:Close(false)
  end
  restoreNativeAnchors()
 end)
 editMode:HookScript('OnHide',onNativeEditModeHidden)
end

local function tryRegister()
 local manager=EditModeManagerFrame
 if not manager or type(manager.IsInitialized)~='function' or not manager:IsInitialized() then
  return false
 end
 installEditModeHooks(manager)
 if manager:IsShown() then return false end

 local enumIndices=Enum and Enum.EditModeStatusTrackingBarSystemIndices
 local allDone=true
 for _,target in ipairs(targets) do
  if not target.registered and not target.warned then
   local frame=_G[target.global]
   local system,index=editModeSystem(target)
   if frame and system and (not target.systemIndex or enumIndices) then
    if type(frame.IsInitialized)~='function' or not frame:IsInitialized()
      or type(frame.GetWidth)~='function' or type(frame.GetHeight)~='function'
      or frame:GetWidth()<=1 or frame:GetHeight()<=1 then
     allDone=false
    elseif frame.system~=system or frame.systemIndex~=index
      or manager:GetRegisteredSystemFrame(system,index)~=frame then
     warn(target,'the frame is not registered to its verified Edit Mode system')
    elseif type(frame.ApplySystemAnchor)~='function' then
     warn(target,'the native Edit Mode anchor restoration method is unavailable')
    elseif type(frame.IsProtected)~='function' then
     warn(target,'the frame protected status cannot be verified')
    elseif frame:IsProtected() then
     warn(target,'the frame is protected and cannot be moved safely')
    else
     local ready=true
     if target.follower then
      local follower=_G[target.follower]
      local followerIndex=enumIndices and enumIndices[target.followerIndex]
      if not follower or not followerIndex or type(follower.IsInitialized)~='function'
       or not follower:IsInitialized() then
       ready=false
      elseif follower.system~=system or follower.systemIndex~=followerIndex
       or manager:GetRegisteredSystemFrame(system,followerIndex)~=follower
       or type(follower.ApplySystemAnchor)~='function'
       or type(follower.IsProtected)~='function' or follower:IsProtected() then
       warn(target,'the second status bar is not a verified unprotected Edit Mode frame')
       ready=false
      elseif not ns.LayoutManager:RegisterFollower(target.id,frame,follower) then
       ready=false
      else
       target.followerFrame=follower
      end
     end
     if ready then
      target.frame=frame
      target.registered=ns.LayoutManager:Register(target.id,frame)==true
      if not target.registered then
       warn(target,'Armory Layout Manager rejected the frame')
      end
     else
      allDone=false
     end
    end
   else
    allDone=false
   end
  end
 end
 for _,target in ipairs(targets) do
  if not target.registered and not target.warned then allDone=false end
 end
 return allDone
end

events=CreateFrame('Frame')
events:RegisterEvent('ADDON_LOADED')
events:RegisterEvent('PLAYER_LOGIN')
events:RegisterEvent('PLAYER_ENTERING_WORLD')
events:SetScript('OnEvent',function() tryRegister() end)
onUpdate=function(self,elapsed)
 if nativeExitPending then
  if EditModeManagerFrame and EditModeManagerFrame:IsShown() then return end
  if inCombat() then return end
  nativeExitPending=false
  applyNativeExitPositions()
 end
 self.elapsed=(self.elapsed or 0)+elapsed
 if self.elapsed<.25 then return end
 self.elapsed=0
 if tryRegister() then
  self:SetScript('OnUpdate',nil)
  self:UnregisterEvent('ADDON_LOADED')
  self:UnregisterEvent('PLAYER_LOGIN')
  self:UnregisterEvent('PLAYER_ENTERING_WORLD')
 end
end
events:SetScript('OnUpdate',onUpdate)
