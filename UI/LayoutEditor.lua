-- Armory Prototype: accent-colored drag overlays for registered frames.
local _,ns=...
ns.LayoutEditor=ns.LayoutEditor or {}
local E=ns.LayoutEditor
E.overlays=E.overlays or {}
E.gridLines=E.gridLines or {}
E.gridParent=E.gridParent or nil
local function combat() return InCombatLockdown and InCombatLockdown() end
local function accent()
 if ns.GetAccentColor then return ns.GetAccentColor() end
 return .86,.67,.32
end
local function DrawGrid(self)
 if not self.gridParent then
  self.gridParent=CreateFrame('Frame',nil,UIParent)
  self.gridParent:SetAllPoints(UIParent)
  self.gridParent:SetFrameStrata('HIGH')
  self.gridParent:SetFrameLevel(1)
  self.gridParent:EnableMouse(false)
 end
 local parent=self.gridParent
 local g=ns.LayoutManager:GetGridSettings()
 for _,line in ipairs(self.gridLines) do line:Hide() end
 if not g.show and not g.centerlines then parent:Hide();return end
 parent:Show()
 local w,h=UIParent:GetWidth(),UIParent:GetHeight()
 local r,gg,b=accent()
 local index=0
 local function line(vertical,offset,center)
  index=index+1
  local t=self.gridLines[index]
  if not t then t=parent:CreateTexture(nil,'ARTWORK');self.gridLines[index]=t end
  t:ClearAllPoints()
  if vertical then t:SetPoint('LEFT',parent,'LEFT',offset,0);t:SetSize(center and 2 or 1,h)
  else t:SetPoint('BOTTOM',parent,'BOTTOM',0,offset);t:SetSize(w,center and 2 or 1) end
  t:SetColorTexture(r,gg,b,center and math.min(1,g.opacity*2) or g.opacity)
  t:Show()
 end
 if g.show then
  for x=g.size,w-g.size,g.size do line(true,x,false) end
  for y=g.size,h-g.size,g.size do line(false,y,false) end
 end
 if g.centerlines then line(true,w/2,true);line(false,h/2,true) end
end
function E:Refresh()
 if not self.active then return end
 DrawGrid(self)
 for id,frame in pairs(ns.LayoutManager.frames) do
  local o=self.overlays[id]
  if not o then
   o=CreateFrame('Button',nil,UIParent)
   o:SetFrameStrata('FULLSCREEN_DIALOG')
   o:EnableMouse(true)
   o:RegisterForDrag('LeftButton')
   local bg=o:CreateTexture(nil,'BACKGROUND');bg:SetAllPoints();bg:SetColorTexture(.04,.05,.07,.48)
   local border={}
   for i=1,4 do border[i]=o:CreateTexture(nil,'OVERLAY') end
   o.border=border
   local label=o:CreateFontString(nil,'OVERLAY','GameFontNormal')
   label:SetPoint('CENTER');label:SetText(id)
   o:SetScript('OnDragStart',function(self)
    if combat() or (frame.IsProtected and frame:IsProtected()) then return end
    self.moving=true
    frame:SetMovable(true);frame:StartMoving()
   end)
   o:SetScript('OnDragStop',function(self)
    if not self.moving then return end
    self.moving=false;frame:StopMovingOrSizing()
    ns.LayoutManager:SnapPosition(id,IsShiftKeyDown and IsShiftKeyDown())
    ns.LayoutManager:Preview(id)
    E:Refresh()
   end)
   self.overlays[id]=o
  end
  o:ClearAllPoints();o:SetPoint('CENTER',frame,'CENTER')
  o:SetSize(math.max(60,frame:GetWidth()*frame:GetEffectiveScale()/UIParent:GetEffectiveScale()),
    math.max(28,frame:GetHeight()*frame:GetEffectiveScale()/UIParent:GetEffectiveScale()))
  local r,g,b=accent()
  for _,t in ipairs(o.border) do t:SetColorTexture(r,g,b,1) end
  local a,b,c,d=o.border[1],o.border[2],o.border[3],o.border[4]
  a:ClearAllPoints();a:SetPoint('TOPLEFT');a:SetPoint('TOPRIGHT');a:SetHeight(2)
  b:ClearAllPoints();b:SetPoint('BOTTOMLEFT');b:SetPoint('BOTTOMRIGHT');b:SetHeight(2)
  c:ClearAllPoints();c:SetPoint('TOPLEFT');c:SetPoint('BOTTOMLEFT');c:SetWidth(2)
  d:ClearAllPoints();d:SetPoint('TOPRIGHT');d:SetPoint('BOTTOMRIGHT');d:SetWidth(2)
  o:SetShown(not (frame.IsProtected and frame:IsProtected()))
 end
end
function E:Open()
 if combat() then print('Armory: Exit combat before editing layouts.');return end
 if self.active then return end
 local ok=ns.LayoutManager:Begin();if not ok then return end
 self.active=true;self:Refresh()
 print('Armory Layout Edit: drag outlines. /armoryedit apply or /armoryedit cancel')
end
function E:Close(save)
 if not self.active or combat() then return end
 if save then ns.LayoutManager:Apply() else ns.LayoutManager:Cancel() end
 self.active=false
 for _,o in pairs(self.overlays) do o:Hide() end
 if self.gridParent then self.gridParent:Hide() end
end
SLASH_ARMORYLAYOUT1='/armoryedit'
SlashCmdList.ARMORYLAYOUT=function(msg)
 msg=(msg or ''):lower():match('^%s*(.-)%s*$')
 if msg=='apply' then E:Close(true)
 elseif msg=='cancel' then E:Close(false)
 elseif E.active then E:Close(false)
 else E:Open() end
end
