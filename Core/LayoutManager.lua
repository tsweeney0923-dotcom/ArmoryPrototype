-- Armory Prototype: universal layout state and frame registry.
local _,ns=...
ns.LayoutManager=ns.LayoutManager or {}
local M=ns.LayoutManager
M.frames=M.frames or {}
M.defaultPositions=M.defaultPositions or {}
local function db()
 ArmoryPrototypeDB=ArmoryPrototypeDB or {}
 ArmoryPrototypeDB.layouts=ArmoryPrototypeDB.layouts or {}
 return ArmoryPrototypeDB.layouts
end
local function combat() return InCombatLockdown and InCombatLockdown() end
local function copy(p) return p and {p[1],p[2],p[3],p[4],p[5]} end
local function anchor(f)
 local point,relative,relativePoint,x,y=f:GetPoint(1)
 -- Save absolute offsets against UIParent; avoid storing frame references.
 local cx,cy=f:GetCenter()
 local ux,uy=UIParent:GetCenter()
 if not cx or not ux then return nil end
 return {'CENTER','UIParent','CENTER',cx-ux,cy-uy}
end
function M:Register(id,frame,defaultPosition)
 if type(id)~='string' or not frame then return false end
 self.frames[id]=frame
 if not self.defaultPositions[id] then
  local initial=defaultPosition or anchor(frame)
  if initial then self.defaultPositions[id]=copy(initial) end
 end
 local saved=db()[id]
 if saved and not combat() then
  frame:ClearAllPoints()
  frame:SetPoint('CENTER',UIParent,'CENTER',saved[4],saved[5])
 end
 if ns.LayoutEditor and ns.LayoutEditor.active then ns.LayoutEditor:Refresh() end
 return true
end
function M:ApplySavedPositions(saved)
 if combat() then return false end
 saved=type(saved)=='table' and saved or {}
 for id,frame in pairs(self.frames) do
  if frame then
   local position=saved[id]
   if type(position)=='table' and type(position[4])=='number' and type(position[5])=='number' then
    frame:ClearAllPoints()
    frame:SetPoint('CENTER',UIParent,'CENTER',position[4],position[5])
   else
    local initial=self.defaultPositions[id]
    if initial then
     frame:ClearAllPoints()
     frame:SetPoint('CENTER',UIParent,'CENTER',initial[4],initial[5])
    end
   end
  end
 end
 return true
end
function M:Begin()
 if combat() then return false,'Cannot edit layout during combat.' end
 self.original={}
 self.pending={}
 for id,frame in pairs(self.frames) do
  local p=anchor(frame)
  self.original[id]=p
  self.pending[id]=copy(p)
 end
 return true
end
function M:Preview(id)
 if not self.pending or not self.frames[id] or combat() then return false end
 local p=anchor(self.frames[id]);if not p then return false end
 self.pending[id]=p
 return true
end
function M:Apply()
 if not self.pending or combat() then return false end
 local store=db()
 for id,p in pairs(self.pending) do store[id]=copy(p) end
 self.original=nil;self.pending=nil
 return true
end
function M:Cancel()
 if not self.original or combat() then return false end
 for id,p in pairs(self.original) do
  local f=self.frames[id]
  if f and p then f:ClearAllPoints();f:SetPoint('CENTER',UIParent,'CENTER',p[4],p[5]) end
 end
 self.original=nil;self.pending=nil
 return true
end
function M:ResetSelected(id)
 local f=self.frames[id]
 if not f or combat() or not self.pending then return false end
 f:ClearAllPoints();f:SetPoint('CENTER',UIParent,'CENTER',0,0)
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
 if ignoreSnap or not self:GetGridSettings().snap or combat() then return false end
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
