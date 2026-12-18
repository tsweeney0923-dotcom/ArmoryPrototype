local frames = {}
local combat = false
local layout = {windowWidth=600, windowHeight=500, itemSize=36, itemPadding=4}
local saved = {}
local methods = {}
local widget

local noop = {
 'SetPoint', 'ClearAllPoints', 'SetFrameStrata', 'SetMovable', 'SetClampedToScreen',
 'EnableMouse', 'RegisterForDrag', 'RegisterForClicks', 'RegisterEvent', 'SetFrameLevel',
 'SetAllPoints', 'SetTexture', 'SetBackdrop', 'SetBackdropColor', 'SetBackdropBorderColor',
 'SetFont', 'SetTextColor', 'SetAlpha', 'SetAutoFocus', 'SetTextInsets', 'SetVertexColor',
 'SetScrollChild'
}
for _,name in ipairs(noop) do methods[name]=function() end end
function methods:SetScript(name,callback) self.scripts[name]=callback end
function methods:SetSize(width,height) self.width,self.height=width,height end
function methods:SetWidth(width) self.width=width end
function methods:SetHeight(height) self.height=height end
function methods:GetWidth() return self.width end
function methods:GetHeight() return self.height end
function methods:GetFrameLevel() return 1 end
function methods:SetResizable(value) self.resizable=value end
function methods:SetResizeBounds(...) self.bounds={...} end
function methods:StartSizing(point)
 assert(self.resizable, 'Frame is not resizable')
 self.sizing=point
end
function methods:StopMovingOrSizing() self.sizing=nil end
function methods:SetText(value) self.value=value end
function methods:Show() self.shown=true end
function methods:Hide() self.shown=false end
function methods:SetShown(value) self.shown=value end
function methods:IsShown() return self.shown end
function methods:CreateTexture() return widget(self) end
function methods:CreateFontString() return widget(self) end
widget=function(parent)
 local frame=setmetatable({parent=parent,width=100,height=100,scripts={}}, {__index=methods})
 frames[#frames+1]=frame
 return frame
end

UIParent=widget()
UIParent:SetSize(1600,1000)
ArmoryPrototypeDB={}
SlashCmdList={}
STANDARD_TEXT_FONT='font'
InCombatLockdown=function() return combat end
CreateFrame=function(kind,name,parent)
 local frame=widget(parent)
 frame.name=name
 if kind=='ScrollFrame' then frame.ScrollBar=widget(frame) end
 return frame
end
local categories={}
function categories:GetViewMode() return 'category' end
function categories:GetLayoutSettings() return layout end
function categories:ApplyWindowPosition() end
function categories:ClampToScreen() end
function categories:GetWindowResizeBounds()
 return 330,300,UIParent:GetWidth()-20,UIParent:GetHeight()-20
end
function categories:TrackWindowResizeBounds(frame)
 frame:SetResizeBounds(self:GetWindowResizeBounds(frame))
end
function categories:SetLayoutOption(key,value)
 saved[key]=value
 layout[key]=value
 return true
end
local ns={InventoryData={},InventoryCategories=categories}
function ns.InventoryData:GetKey() return 'Current-Realm' end
function ns.InventoryData:GetCharacters() return {['Current-Realm']={},['Other-Realm']={}} end
assert(loadfile('Modules/Bags/InventoryWindow.lua'))('ArmoryPrototype',ns)
ns.InventoryWindow:Build()
ns.InventoryWindow.Refresh=function() end

local win
for _,frame in ipairs(frames) do
 if frame.name=='ArmoryInventoryWindow' then win=frame end
end
assert(win and win.resizable, 'inventory window must be resizable')
assert(win.bounds[1]==330 and win.bounds[2]==300 and win.bounds[3]==1580 and win.bounds[4]==980)
local handles={}
for _,frame in ipairs(frames) do
 if frame.parent==win and frame.scripts.OnMouseDown and frame.scripts.OnMouseUp then
  handles[#handles+1]=frame
 end
end
assert(#handles==3, 'expected corner, right and bottom resize handles')

local function resize(handle,point,width,height)
 handle.scripts.OnMouseDown(handle,'LeftButton')
 assert(win.sizing==point)
 win:SetSize(width,height)
 handle.scripts.OnUpdate(handle,.11)
 handle.scripts.OnMouseUp(handle,'LeftButton')
 assert(not win.sizing)
end
resize(handles[1],'BOTTOMRIGHT',720,620)
assert(saved.windowWidth==720 and saved.windowHeight==620)
resize(handles[2],'RIGHT',780,620)
assert(saved.windowWidth==780 and saved.windowHeight==620)
resize(handles[3],'BOTTOM',780,680)
assert(saved.windowWidth==780 and saved.windowHeight==680)
resize(handles[1],'BOTTOMRIGHT',2000,1100)
assert(saved.windowWidth==1580 and saved.windowHeight==980)
resize(handles[1],'BOTTOMRIGHT',100,100)
assert(saved.windowWidth==330 and saved.windowHeight==300)
layout.snapToGrid=true
resize(handles[1],'BOTTOMRIGHT',713,603)
assert(saved.windowWidth==730 and saved.windowHeight==620)
combat=true
handles[1].scripts.OnMouseDown(handles[1],'LeftButton')
assert(not win.sizing, 'resizing must not start in combat')
combat=false
handles[1].scripts.OnMouseDown(handles[1],'RightButton')
assert(not win.sizing, 'only left mouse starts resizing')
local viewAccount
for _,frame in ipairs(frames) do
 if frame.value=='View Account' then viewAccount=frame end
end
assert(viewAccount)
viewAccount.scripts.OnClick()
local browser,inventoryButton,bankButton
for _,frame in ipairs(frames) do
 if frame.name=='ArmoryInventoryCharacterBrowser' then browser=frame end
end
assert(browser and browser.shown)
for _,frame in ipairs(frames) do
 if frame.parent==browser and frame.value=='Inventory' then inventoryButton=frame end
 if frame.parent==browser and frame.value=='Bank' then bankButton=frame end
end
assert(inventoryButton and bankButton)
bankButton.scripts.OnClick()
inventoryButton.scripts.OnClick()
print('Inventory resize tests passed.')
