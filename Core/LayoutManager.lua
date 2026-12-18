-- Armory Prototype: universal layout state and frame registry.
local _,ns=...
ns.LayoutManager=ns.LayoutManager or {}
local M=ns.LayoutManager
M.frames=M.frames or {}
M.defaultPositions=M.defaultPositions or {}
M.displayNames=M.displayNames or {}
M.alwaysShow=M.alwaysShow or {}
M.unavailableTargets=M.unavailableTargets or {}
M.followers=M.followers or {}
local pendingDefaults={}
local pendingPositions={}
local captureWatcher
local function db()
 ArmoryPrototypeDB=ArmoryPrototypeDB or {}
 ArmoryPrototypeDB.layouts=ArmoryPrototypeDB.layouts or {}
 return ArmoryPrototypeDB.layouts
end
local function combat() return InCombatLockdown and InCombatLockdown() end
local function nativeEditModeActive()
 return EditModeManagerFrame and type(EditModeManagerFrame.IsShown)=='function'
  and EditModeManagerFrame:IsShown()
end
local function copyPoint(point)
 if type(point)~='table' then return nil end
 return {point[1],point[2],point[3],point[4],point[5]}
end
local function copySavedPositions(positions)
 local copy={}
 if type(positions)~='table' then return copy end
 for id,position in pairs(positions) do
  if type(id)=='string' and type(position)=='table' then
   copy[id]=copyPoint(position)
  end
 end
 return copy
end
local function copyPosition(position)
 if type(position)~='table' then return nil end
 if type(position[1])=='table' then
  local points={}
  for _,point in ipairs(position) do points[#points+1]=copyPoint(point) end
  return #points>0 and points or nil
 end
 return copyPoint(position)
end
local function copyDefaultPosition(position)
 local points=copyPosition(position)
 if points and type(points[1])~='table' then return {points} end
 return points
end
local function capturePoints(frame)
 if not frame or type(frame.GetPoint)~='function' then return nil end
 local count=type(frame.GetNumPoints)=='function' and frame:GetNumPoints() or 1
 local points={}
 for i=1,count do
  local point,relative,relativePoint,x,y=frame:GetPoint(i)
  if point then points[#points+1]={point,relative,relativePoint,x,y} end
 end
 return #points>0 and points or nil
end
local function anchor(f)
 if not f or type(f.GetCenter)~='function' then return nil end
 local cx,cy=f:GetCenter()
 local ux,uy=UIParent:GetCenter()
 if not cx or not cy or not ux or not uy then return nil end
 local frameScale=f:GetEffectiveScale()
 local parentScale=UIParent:GetEffectiveScale()
 if not frameScale or not parentScale or frameScale<=0 or parentScale<=0 then return nil end
 local scale=frameScale/parentScale
 return {'CENTER','UIParent','CENTER',cx-ux/scale,cy-uy/scale}
end
local function setAnchors(frame,points)
 if not frame or type(points)~='table' then return false end
 frame:ClearAllPoints()
 if type(points[1])=='table' then
  for _,point in ipairs(points) do
   frame:SetPoint(point[1],point[2],point[3],point[4],point[5])
  end
 else
  frame:SetPoint('CENTER',UIParent,'CENTER',points[4],points[5])
 end
 return true
end
local function validSavedPosition(position)
 return type(position)=='table' and type(position[4])=='number'
  and type(position[5])=='number'
end
local function captureFollower(group)
 local leader,follower=group.leader,group.frame
 local x,y=leader:GetCenter()
 local fx,fy=follower:GetCenter()
 local scale,followScale=leader:GetEffectiveScale(),follower:GetEffectiveScale()
 if type(issecretvalue)=='function' and
  (issecretvalue(x) or issecretvalue(y) or issecretvalue(fx) or issecretvalue(fy)
   or issecretvalue(scale) or issecretvalue(followScale)) then return false end
 if type(x)~='number' or type(y)~='number' or type(fx)~='number' or type(fy)~='number'
  or type(scale)~='number' or type(followScale)~='number' or scale<=0 or followScale<=0 then return false end
 local points=capturePoints(follower)
 if not points then return false end
 group.x=(fx*followScale-x*scale)/followScale
 group.y=(fy*followScale-y*scale)/followScale
 group.defaultPositions=points
 return true
end
local function followLeader(id)
 local group=M.followers[id]
 if not group then return end
 group.frame:ClearAllPoints()
 group.frame:SetPoint('CENTER',group.leader,'CENTER',group.x,group.y)
end
function M:RegisterFollower(id,leader,follower)
 if type(id)~='string' or not leader or not follower or combat() or nativeEditModeActive() then return false end
 local group={leader=leader,frame=follower}
 if not captureFollower(group) then return false end
 self.followers[id]=group
 return true
end
local function applyPosition(id,frame,position)
 if position==false then
  local group=M.followers[id]
  if group then setAnchors(group.frame,group.defaultPositions) end
  return setAnchors(frame,M.defaultPositions[id])
 end
 if validSavedPosition(position) then
  local applied=setAnchors(frame,position)
  if applied then followLeader(id) end
  return applied
 end
 return false
end
function M:ApplyPendingPositions()
 if combat() or nativeEditModeActive() then return false end
 for id,position in pairs(pendingPositions) do
  local frame=self.frames[id]
  if frame and self.defaultPositions[id] then
   applyPosition(id,frame,position)
   pendingPositions[id]=nil
  end
 end
 return true
end
function M:CapturePendingDefaults()
 for id,entry in pairs(pendingDefaults) do
  local points=entry.initial or capturePoints(entry.frame)
  if points then
   self.defaultPositions[id]=copyDefaultPosition(points)
   pendingDefaults[id]=nil
  end
 end
 self:ApplyPendingPositions()
 if captureWatcher and not next(pendingDefaults) then
  captureWatcher:SetScript('OnUpdate',nil)
 end
end
local function ensureCaptureWatcher()
 if not captureWatcher then
  captureWatcher=CreateFrame('Frame')
  captureWatcher:RegisterEvent('PLAYER_REGEN_ENABLED')
  captureWatcher:SetScript('OnEvent',function() M:ApplyPendingPositions() end)
 end
 captureWatcher:SetScript('OnUpdate',function() M:CapturePendingDefaults() end)
end
function M:Register(id,frame,defaultPosition)
 if type(id)~='string' or not frame then return false end
 if nativeEditModeActive() then self.deferredProfileApply=true end
 local isNewFrame=self.frames[id]~=frame
 self.frames[id]=frame
 if not self.defaultPositions[id] then
  local initial=copyDefaultPosition(defaultPosition)
  local points=initial or capturePoints(frame)
  if points then
   self.defaultPositions[id]=copyDefaultPosition(points)
  else
   pendingDefaults[id]={frame=frame}
  end
 end
 local pending=pendingPositions[id]
 local saved=self.activeSavedPositions and self.activeSavedPositions[id]
 if self.activeSavedPositions==nil then saved=db()[id] end
 if pending~=nil then
  if self.defaultPositions[id] and not combat() and not nativeEditModeActive() then
   self:ApplyPendingPositions()
  end
 elseif validSavedPosition(saved) then
  if self.defaultPositions[id] and not combat() and not nativeEditModeActive() then
   applyPosition(id,frame,saved)
  else
   pendingPositions[id]=copyPoint(saved)
  end
 elseif nativeEditModeActive() then
  pendingPositions[id]=false
 elseif isNewFrame and self.activeSavedPositions~=nil
  and self.defaultPositions[id] and not combat() and not nativeEditModeActive() then
  applyPosition(id,frame,false)
 end
 if pendingDefaults[id] or pendingPositions[id]~=nil then
  ensureCaptureWatcher()
 end
 if ns.LayoutEditor and ns.LayoutEditor.active then ns.LayoutEditor:Refresh() end
 return true
end
function M:ApplySavedPositions(saved,onlyIDs)
 saved=type(saved)=='table' and saved or {}
 self.activeSavedPositions=copySavedPositions(saved)
 if nativeEditModeActive() then
  self.deferredProfileApply=true
  return false,'Blizzard Edit Mode is active; Armory positions will apply when it closes.'
 end
 local locked=combat()
 for id,frame in pairs(self.frames) do
  if frame and (not onlyIDs or onlyIDs[id]) then
   local position=saved[id]
   local requested=validSavedPosition(position) and copyPoint(position) or false
   if not self.defaultPositions[id] then
    self.defaultPositions[id]=capturePoints(frame)
   end
   if locked then
    pendingPositions[id]=requested
    if not self.defaultPositions[id] then
     pendingDefaults[id]=pendingDefaults[id] or {frame=frame}
    end
    ensureCaptureWatcher()
   elseif self.defaultPositions[id] then
    pendingPositions[id]=requested
    self:ApplyPendingPositions()
   else
    pendingPositions[id]=requested
    pendingDefaults[id]=pendingDefaults[id] or {frame=frame}
    ensureCaptureWatcher()
   end
  end
 end
 if locked then return false,'Layout positions will apply when combat ends.' end
 return true
end
function M:CaptureDefaultPosition(id)
 local frame=self.frames[id]
 if not frame or combat() or nativeEditModeActive() then return false end
 local points=capturePoints(frame)
 if not points then return false end
 local group=self.followers[id]
 if group and not captureFollower(group) then return false end
 self.defaultPositions[id]=copyDefaultPosition(points)
 return true
end
function M:Begin()
 if combat() then return false,'Cannot edit layout during combat.' end
 if nativeEditModeActive() then
  return false,'Close Blizzard Edit Mode before editing Armory layouts.'
 end
 self.original={}
 self.originalFollowers={}
 self.pending={}
 for id,frame in pairs(self.frames) do
  self.original[id]=capturePoints(frame)
  if self.followers[id] then self.originalFollowers[id]=capturePoints(self.followers[id].frame) end
  self.pending[id]=anchor(frame)
 end
 return true
end
function M:Preview(id)
 if not self.pending or not self.frames[id] or combat() or nativeEditModeActive() then return false end
 followLeader(id)
 local p=anchor(self.frames[id]);if not p then return false end
 self.pending[id]=p
 return true
end
function M:Apply()
 if not self.pending or combat() then return false end
 if nativeEditModeActive() then
  return false,'Close Blizzard Edit Mode before applying Armory layouts.'
 end
 local store=db()
 for id,p in pairs(self.pending) do store[id]=copyPoint(p) end
 self.activeSavedPositions=copySavedPositions(store)
 self.original=nil;self.originalFollowers=nil;self.pending=nil
 return true
end
function M:Cancel()
 if not self.original or combat() then return false end
 for id,p in pairs(self.original) do
  local f=self.frames[id]
  local group=self.followers[id]
  local followerPoints=self.originalFollowers and self.originalFollowers[id]
  if group and followerPoints then setAnchors(group.frame,followerPoints) end
  if f and p then setAnchors(f,p) end
 end
 self.original=nil;self.originalFollowers=nil;self.pending=nil
 return true
end
function M:ResetSelected(id)
 local f=self.frames[id]
 local initial=self.defaultPositions[id]
 if not f or not initial or combat() or nativeEditModeActive() or not self.pending then return false end
 setAnchors(f,initial)
 return self:Preview(id)
end

-- Layout grid preferences are independent of the saved module positions.
function M:GetGridSettings()
 ArmoryPrototypeDB=ArmoryPrototypeDB or {}
 local g=ArmoryPrototypeDB.layoutGrid
 if type(g)~='table' then g={};ArmoryPrototypeDB.layoutGrid=g end
 if g.show==nil then g.show=false end
 if g.snap==nil then g.snap=false end
 if g.centerlines==nil then g.centerlines=true end
 g.size=math.max(8,math.min(128,tonumber(g.size) or 32))
 g.opacity=math.max(.05,math.min(.75,tonumber(g.opacity) or .25))
 return g
end
function M:SetGridOption(key,value)
 local g=self:GetGridSettings()
 if key=='show' or key=='snap' or key=='centerlines' then g[key]=value==true
 elseif key=='size' then
  if type(value)~='number' then return false end
  g.size=math.max(8,math.min(128,math.floor(value+.5)))
 elseif key=='opacity' then
  if type(value)~='number' then return false end
  g.opacity=math.max(.05,math.min(.75,value))
 else return false end
 if ns.LayoutEditor and ns.LayoutEditor.active then ns.LayoutEditor:Refresh() end
 return true
end
function M:SnapPosition(id,ignoreSnap)
 if ignoreSnap or not self:GetGridSettings().snap or combat() or nativeEditModeActive() then return false end
 local f=self.frames[id]
 if not f or (f.IsProtected and f:IsProtected()) then return false end
 local x,y=f:GetCenter();local ux,uy=UIParent:GetCenter()
 if not x or not ux then return false end
 local step=self:GetGridSettings().size
 local function round(n) return math.floor(n/step+.5)*step end
 f:ClearAllPoints()
 f:SetPoint('CENTER',UIParent,'CENTER',round(x-ux),round(y-uy))
 return true
end
