local frames, combat = {}, false
local methods = {}
local noop = {
 'SetFrameStrata','SetToplevel','SetClampedToScreen','EnableMouse','SetMovable',
 'RegisterForDrag','RegisterForClicks','RegisterEvent','SetFrameLevel','SetAllPoints',
 'SetTexture','SetBackdrop','SetBackdropColor','SetBackdropBorderColor','SetFont',
 'SetTextColor','SetAlpha','SetAutoFocus','SetTextInsets','SetVertexColor','SetScrollChild',
 'SetAttribute','SetResizable','SetResizeBounds'
}
for _,name in ipairs(noop) do methods[name]=function() end end
local function widget(parent,kind,name)
 local frame=setmetatable({parent=parent,kind=kind,name=name,width=100,height=100,
  scripts={},shown=true,points={}}, {__index=methods})
 frames[#frames+1]=frame
 return frame
end
function methods:SetScript(name,callback) self.scripts[name]=callback end
function methods:HookScript(name,callback) self.scripts[name]=callback end
function methods:SetSize(w,h) self.width,self.height=w,h end
function methods:SetWidth(w) self.width=w end
function methods:SetHeight(h) self.height=h end
function methods:GetWidth() return self.width end
function methods:GetHeight() return self.height end
function methods:GetFrameLevel() return 1 end
function methods:SetPoint(...)
 local args={...}
 self.points[#self.points+1]=args
 if self.kind=='ScrollFrame' and args[1]=='BOTTOMRIGHT' and type(args[2])=='number' then
  local inset=-args[2]
  self.width=self.width+(self.inset or inset)-inset
  self.inset=inset
 end
end
function methods:ClearAllPoints() self.points={} end
function methods:GetVerticalScroll() return self.offset or 0 end
function methods:SetVerticalScroll(value) self.offset=value end
function methods:UpdateScrollChildRect() self.updates=(self.updates or 0)+1 end
function methods:SetText(value) self.value=value end
function methods:GetText() return self.value end
function methods:Show()
 local wasShown=self.shown
 self.shown=true
 if not wasShown and self.scripts.OnShow then self.scripts.OnShow(self) end
end
function methods:Hide()
 local wasShown=self.shown
 self.shown=false
 if wasShown and self.scripts.OnHide then self.scripts.OnHide(self) end
end
function methods:SetShown(value) if value then self:Show() else self:Hide() end end
function methods:IsShown() return self.shown end
function methods:CreateTexture() return widget(self) end
function methods:CreateFontString() return widget(self) end
UIParent=widget(nil,'root')
UIParent:SetSize(1600,1000)
CreateFrame=function(kind,name,parent)
 local frame=widget(parent,kind,name)
 if kind=='ScrollFrame' then
  frame:SetSize(220,100)
  frame.ScrollBar=widget(frame,'Slider')
 end
 return frame
end
InCombatLockdown=function() return combat end
STANDARD_TEXT_FONT='font'
SlashCmdList={}
Enum={BankType={Character=1,Account=2}}
ArmoryPrototypeDB={}
local slots={}
for i=1,20 do slots[i]={id=i,name='Item '..i,count=1,quality=1} end
local snapshot={tabIDs={1},tabs={[1]={name='Tab',size=50,slots=slots}}}
local categories={}
local cacheView='all'
local categoryMode=false
function categories:GetBankLayoutSettings()
 return {windowWidth=500,windowHeight=500,horizontalSpacing=4,verticalSpacing=8,cacheView=cacheView}
end
function categories:TrackWindowResizeBounds() end
function categories:ClampToScreen() end
function categories:GetViewMode() return categoryMode and 'category' or 'unified' end
function categories:Group(items) return {Miscellaneous=items} end
function categories:GetOrder() return {'Miscellaneous'} end
function categories:IsCollapsed() return false end
local ns={InventoryCategories=categories,ModuleManager={IsEnabled=function() return true end},
 BankData={GetSnapshot=function() return snapshot end}}
assert(loadfile('UI/PanelTemplate.lua'))('ArmoryPrototype',ns)
assert(loadfile('Modules/Bags/BankWindow.lua'))('ArmoryPrototype',ns)
ns.BankWindow:Toggle()
local scroll,search,event
for _,frame in ipairs(frames) do
 if frame.kind=='ScrollFrame' then scroll=frame end
 if frame.kind=='EditBox' then search=frame end
 if frame.scripts.OnEvent then event=frame end
end
assert(scroll and search and event and scroll.ScrollBar.shown)
local bankItems, cachedButton=0
for _,item in ipairs(frames) do
 if item.item and item.shown then
  bankItems=bankItems+1
  cachedButton=item
 end
end
assert(bankItems>0)
local tooltipLines = {}
GameTooltip={}
function GameTooltip:SetOwner(owner) self.owner=owner end
function GameTooltip:SetText(value) tooltipLines[#tooltipLines+1]=value end
function GameTooltip:AddLine(value) tooltipLines[#tooltipLines+1]=value end
function GameTooltip:Show() end
cachedButton.scripts.OnEnter(cachedButton)
assert(tooltipLines[#tooltipLines]=='Cached bank item - may be outdated')
local tooltip=GameTooltip
GameTooltip=nil
cachedButton.scripts.OnEnter(cachedButton)
cachedButton.scripts.OnLeave(cachedButton)
GameTooltip=tooltip
search:SetText('no match')
search.scripts.OnTextChanged(search)
assert(not scroll.ScrollBar.shown, 'filtered bank content should not reserve empty slots')
search:SetText('')
search.scripts.OnTextChanged(search)
assert(scroll.ScrollBar.shown)
scroll.offset=50
combat=true
local updates=scroll.updates
search:SetText('no match')
search.scripts.OnTextChanged(search)
assert(scroll.updates==updates, 'bank layout must defer during combat')
combat=false
event.scripts.OnEvent(event,'PLAYER_REGEN_ENABLED')
assert(not scroll.ScrollBar.shown and scroll.offset==0)
search:SetText('')
search.scripts.OnTextChanged(search)
cacheView='liveOnly'
ns.BankWindow:Refresh()
for _,item in ipairs(frames) do
 assert(not (item.item and item.shown),'live-only mode must not display cached bank items')
end
cacheView='all'
ns.BankWindow:Refresh()
ns.BankWindow:Toggle()
snapshot.tabIDs={1,2}
snapshot.tabs[2]={name='Other tab',size=1,slots={{id=42,name='Cached other tab item'}}}
local selectedTab,bankShown=1,true
BankFrame={
 IsShown=function() return bankShown end,
 GetActiveBankType=function() return 1 end,
 SetAlpha=function(self,value) self.alpha=value end,
 BankPanel={
  IsShown=function() return true end,
  GetActiveBankType=function() return 1 end,
  GetSelectedTabID=function() return selectedTab end,
 }
}
C_Bank={FetchPurchasedBankTabIDs=function() return {1,2} end}
local pickups,uses={},{}
local failEmptyRead=false
C_Container={
 GetContainerNumSlots=function(tab) return tab==1 and 2 or 1 end,
 GetContainerItemInfo=function(tab,slot)
  if failEmptyRead and tab==1 and slot==2 then error('slot unavailable') end
  if tab==1 and slot==1 then return {itemID=101,itemName='Live item',stackCount=1} end
  if tab==2 and selectedTab==2 then return {itemID=42,itemName='Live second tab',stackCount=1} end
 end,
 PickupContainerItem=function(tab,slot) pickups[#pickups+1]={tab,slot} end,
 UseContainerItem=function(tab,slot,_,bankType) uses[#uses+1]={tab,slot,bankType} end,
}
ns.BankWindow:Toggle()
local otherTabButton,liveButton,emptyButton
for _,item in ipairs(frames) do
 if item.item and item.item.id==42 and item.shown then otherTabButton=item end
 if item.item and item.item.id==101 and item.shown then liveButton=item end
 if item.containerID==1 and item.slot==2 and not item.item and item.shown then emptyButton=item end
end
assert(otherTabButton and liveButton and emptyButton,
 'live items, empty deposit slots, and non-selected cached tabs must be displayed')
tooltipLines={}
otherTabButton.scripts.OnEnter(otherTabButton)
assert(tooltipLines[#tooltipLines]=='Select this tab to use this item')
otherTabButton.scripts.OnClick(otherTabButton,'LeftButton')
assert(#pickups==0,'non-selected tabs must be read-only')
liveButton.scripts.OnClick(liveButton,'LeftButton')
liveButton.scripts.OnClick(liveButton,'RightButton')
emptyButton.scripts.OnReceiveDrag(emptyButton)
assert(#pickups==2 and pickups[1][1]==1 and pickups[1][2]==1
 and pickups[2][1]==1 and pickups[2][2]==2,
 'live items must be withdrawable and verified empty slots must accept deposits')
assert(#uses==1 and uses[1][1]==1 and uses[1][2]==1 and uses[1][3]==1)
categoryMode=true
ns.BankWindow:Refresh()
emptyButton=nil
for _,item in ipairs(frames) do
 if item.containerID==1 and item.slot==2 and not item.item and item.shown then emptyButton=item end
end
assert(emptyButton,'category view must expose verified empty deposit slots')
failEmptyRead=true
ns.BankWindow:Refresh()
for _,item in ipairs(frames) do
 assert(not (item.containerID==1 and item.slot==2 and not item.item and item.shown),
  'an unreadable slot must not be presented as an empty deposit slot')
end
failEmptyRead=false
categoryMode=false
selectedTab=2
ns.BankWindow:Refresh()
for _,item in ipairs(frames) do
 if item.item and item.item.id==42 and item.shown then otherTabButton=item end
end
otherTabButton.scripts.OnClick(otherTabButton,'LeftButton')
assert(#pickups==3 and pickups[3][1]==2,'native tab changes must enable the selected tab')
bankShown=false
otherTabButton.scripts.OnClick(otherTabButton,'LeftButton')
assert(#pickups==3,'closing the native bank must disable transactions')
bankShown=true
ns.BankWindow:SetReplacement(true)
assert(BankFrame.alpha==0,'enabled replacement must suppress the native presentation')
ns.BankWindow:SetReplacement(false)
assert(BankFrame.alpha==1,'disabling replacement must restore the native presentation')
print('Bank scroll layout tests passed.')
