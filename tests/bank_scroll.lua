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
function categories:GetBankLayoutSettings()
 return {windowWidth=500,windowHeight=500,horizontalSpacing=4,verticalSpacing=8}
end
function categories:TrackWindowResizeBounds() end
function categories:ClampToScreen() end
function categories:GetViewMode() return 'unified' end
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
  assert(item._armoryTriageTooltipOwner, 'bank item buttons must identify their tooltip context')
 end
end
assert(bankItems>0)
local tooltipLines, presented = {}, nil
GameTooltip={}
function GameTooltip:SetOwner(owner) self.owner=owner end
function GameTooltip:SetText(value) tooltipLines[#tooltipLines+1]=value end
function GameTooltip:AddLine(value) tooltipLines[#tooltipLines+1]=value end
function GameTooltip:Show() end
function GameTooltip:RefreshData() tooltipLines={} end
ns.ItemTooltipPresenter={
 CanRefresh=function() return true end,
 AppendArmory=function(_,tooltip,item,refresh) presented={item=item,refresh=refresh} end,
}
cachedButton.scripts.OnEnter(cachedButton)
assert(presented and presented.item==cachedButton.item)
assert(tooltipLines[#tooltipLines]=='Cached bank item - may be outdated')
presented.refresh()
assert(tooltipLines[#tooltipLines]=='Cached bank item - may be outdated')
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
ns.BankWindow:Toggle()
snapshot.tabIDs={1,2}
snapshot.tabs[2]={name='Other tab',size=1,slots={{id=42,name='Cached other tab item'}}}
BankFrame={IsShown=function() return true end, GetActiveBankType=function() return 1 end}
C_Bank={FetchPurchasedBankTabIDs=function() return {1,2} end}
C_Container={GetContainerNumSlots=function() return 1 end, GetContainerItemInfo=function() return nil end}
ns.BankWindow:Toggle()
local otherTabButton
for _,item in ipairs(frames) do
 if item.item and item.item.id==42 and item.shown then otherTabButton=item end
end
assert(otherTabButton, 'non-selected cached bank tab must be displayed')
tooltipLines,presented={},nil
otherTabButton.scripts.OnEnter(otherTabButton)
assert(presented and presented.item==otherTabButton.item, 'non-selected tab must use Armory tooltip context')
assert(tooltipLines[#tooltipLines]=='Select this tab to use this item')
presented.refresh()
assert(tooltipLines[#tooltipLines]=='Select this tab to use this item')
print('Bank scroll layout tests passed.')
