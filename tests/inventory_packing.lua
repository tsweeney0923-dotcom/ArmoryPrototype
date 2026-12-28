local frames={}
local methods={}
local function widget(parent,kind,name)
 local frame=setmetatable({parent=parent,kind=kind,name=name,width=100,height=100,
  scripts={},points={},shown=true}, {__index=methods})
 frames[#frames+1]=frame
 return frame
end
local noop={'SetFrameStrata','SetMovable','SetClampedToScreen','EnableMouse',
 'RegisterForDrag','RegisterForClicks','SetFrameLevel','SetAllPoints',
 'SetTexture','SetBackdrop','SetBackdropColor','SetBackdropBorderColor','SetFont',
 'SetTextColor','SetAlpha','SetAutoFocus','SetTextInsets','SetVertexColor','SetScrollChild',
 'SetColorTexture','SetJustifyH','SetWordWrap'}
for _,name in ipairs(noop) do methods[name]=function() end end
function methods:SetTexture(value) self.texture=value;self.colorTexture=nil end
function methods:SetColorTexture(...) self.colorTexture={...};self.texture=nil end
function methods:SetBackdropColor(...) self.backdropColor={...} end
function methods:SetBackdropBorderColor(...) self.backdropBorderColor={...} end
function methods:SetScript(name,callback) self.scripts[name]=callback end
function methods:HookScript(name,callback)
 self.hookCounts=self.hookCounts or {}
 self.hookCounts[name]=(self.hookCounts[name] or 0)+1
 local previous=self.scripts[name]
 self.scripts[name]=function(...)
  if previous then previous(...) end
  callback(...)
 end
end
function methods:RegisterEvent(name) self.events=self.events or {};self.events[name]=true end
function methods:SetID(value) self.id=value end
function methods:GetParent() return self.parent end
function methods:SetParent(parent) self.parent=parent end
function methods:SetSize(w,h) self.width,self.height=w,h end
function methods:SetWidth(w) self.width=w end
function methods:SetHeight(h) self.height=h end
function methods:GetWidth() return self.width end
function methods:GetHeight() return self.height end
function methods:GetEffectiveScale() return 1 end
function methods:GetFrameLevel() return 1 end
function methods:GetLeft() return nil end
function methods:GetRight() return nil end
function methods:GetTop() return nil end
function methods:GetBottom() return nil end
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
function methods:UpdateScrollChildRect() end
function methods:SetResizable(value) self.resizable=value end
function methods:SetResizeBounds(...) self.bounds={...} end
function methods:StartSizing(point) assert(self.resizable);self.sizing=point end
function methods:StopMovingOrSizing() self.sizing=nil end
function methods:SetText(value) self.value=value end
function methods:GetText() return self.value end
function methods:GetStringWidth() return #(self.value or '')*7 end
function methods:GetNormalTexture() return nil end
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
function methods:IsMouseOver() return self.mouseOver==true end
function methods:CreateTexture() return widget(self) end
function methods:CreateFontString() return widget(self) end

UIParent=widget(nil,'root')
UIParent:SetSize(1600,1000)
CreateFrame=function(kind,name,parent)
 local frame=widget(parent,kind,name)
 if kind=='ScrollFrame' then
  frame:SetSize(900,300)
  frame.ScrollBar=widget(frame,'Slider')
 end
 return frame
end
local combat=false
InCombatLockdown=function() return combat end
issecretvalue=function() return false end
SlashCmdList={}
STANDARD_TEXT_FONT='font'
date=function() return 'recorded' end
time=function() return 1 end
Enum={ItemQuality={Poor=0},BankType={Character=1,Account=2}}
EXPANSION_NAME8='Shadowlands'
EXPANSION_NAME9='Dragonflight'
EXPANSION_NAME10='The War Within'
C_Item={
 GetItemInfoInstant=function(id)
  if id==4 then return id,nil,nil,nil,nil,7,9 end
  if id==5 then return id,nil,nil,nil,nil,7,5 end
  return id,nil,nil,nil,nil,4,1
 end,
 GetItemInfo=function(id)
  if type(id)=='string' then id=tonumber(id:match('%d+')) end
  local expansion=({[1]=8,[2]=9,[3]=10})[id]
  local subtype=({[4]='Herb',[5]='Cloth'})[id] or 'Plate'
  local classID=({[4]=7,[5]=7})[id] or 4
  local subclassID=({[4]=9,[5]=5})[id] or 1
  local className=classID==7 and 'Trade Goods' or 'Armor'
  local equipLoc=classID==7 and '' or 'INVTYPE_CHEST'
  return 'Item '..id,'item:'..id,2,id*10,1,className,subtype,1,equipLoc,1,0,classID,subclassID,0,expansion
 end
}
ArmoryPrototypeDB={inventoryUI={
 profileLayouts={Tester={layoutMode='compact',recentCategory=false,showFreeSpace=false}},
 profileGroups={Tester={Armor='Expansion'}}
}}
local items={
 {id=1,name='One',quality=2,count=1,bag=0,slot=1},
 {id=2,name='Two',quality=2,count=1,bag=0,slot=2},
 {id=3,name='Three',quality=2,count=1,bag=0,slot=3}
}
local activeProfile='Tester'
local ns={ProfileManager={GetActiveProfileName=function() return activeProfile end},InventoryData={}}
local captureSuccess=false
local equipped={}
function ns.InventoryData:GetKey() return 'Current-Realm' end
function ns.InventoryData:GetItems()
 local copy={}
 for _,item in ipairs(items) do copy[#copy+1]=item end
 return copy
end
function ns.InventoryData:GetEquippedItems() return equipped end
function ns.InventoryData:GetCharacter() return {name='Current',updated=1} end
function ns.InventoryData:GetCharacters() return {['Current-Realm']={}} end
function ns.InventoryData:GetNewItems() return {} end
function ns.InventoryData:Capture() return captureSuccess,'not available' end
local function load(path) assert(loadfile(path))('ArmoryPrototype',ns) end
load('Core/Items/ItemClassification.lua')
load('Modules/Bags/InventoryCategories.lua')
load('Modules/Bags/CategoryEngine.lua')
load('Modules/Bags/JunkManager.lua')
assert(type(ns.InventoryCategories.AllItemsGroupKey)=='function'
 and type(ns.InventoryCategories.IsAllItemsGroupCollapsed)=='function',
 'All Items grouping must be available immediately after load')
assert(ns.InventoryCategories:AllItemsGroupKey({id=1},'Quality')=='Unknown',
 'missing quality must not be presented as a known quality')
load('UI/PanelTemplate.lua')
load('Modules/Bags/InventoryWindow.lua')
ns.InventoryWindow:Build()
ns.InventoryWindow:Open()
ns.InventoryWindow:Refresh(true)
local scroll
for _,frame in ipairs(frames) do if frame.kind=='ScrollFrame' then scroll=frame end end
local function subgroupHeaders()
 local result={}
 for _,frame in ipairs(frames) do
  if frame.categoryName=='Armor' and frame.subgroupName and frame.shown then
   result[frame.subgroupName]=frame
  end
 end
 return result
end
local headers=subgroupHeaders()
assert(headers.Dragonflight and headers.Shadowlands and headers['The War Within'])
items[1].quality=3
assert(ns.InventoryCategories:SetPreviewGroupBy('Armor','Quality'))
ns.InventoryWindow:Refresh(true)
headers=subgroupHeaders()
assert(headers.Rare and headers.Uncommon and not headers.Dragonflight,
 'category Group By preview must regroup the displayed items')
ns.InventoryCategories:DiscardPreview()
ns.InventoryWindow:Refresh(true)
headers=subgroupHeaders()
assert(headers.Dragonflight and headers.Shadowlands and not headers.Rare,
 'canceling the preview must restore the saved grouping')
items[1].quality=2
items[1].inEquipmentSet=true
items[1].equipmentSetNames='Tank, Damage'
items[2].inEquipmentSet=true
assert(ns.InventoryCategories:SetPreviewGroupBy('Equipment Sets','Equipment Set'))
ns.InventoryWindow:Refresh(true)
local setHeaders={}
for _,frame in ipairs(frames) do
 if frame.shown and frame.categoryName=='Equipment Sets' and frame.subgroupName then
  setHeaders[frame.subgroupName]=true
 end
end
assert(setHeaders['Tank, Damage'] and setHeaders.Unknown, 'equipment-set grouping must retain unknown entries')
ns.InventoryCategories:DiscardPreview()
items[1].inEquipmentSet=nil
items[1].equipmentSetNames=nil
items[2].inEquipmentSet=nil
ns.InventoryWindow:Refresh(true)
headers=subgroupHeaders()
assert(headers.Dragonflight.points[1][5]==headers.Shadowlands.points[1][5],
 'wide layout should place expansion groups side by side')
local count=0
for _,frame in ipairs(frames) do
 if frame.item and frame.shown then
  count=count+1
  assert(frame.width==36 and frame.height==36, 'packing must not stretch icons')
 end
end
assert(count==3, 'every item must render once')
local cachedButton
for _,frame in ipairs(frames) do
 if frame.item and frame.shown then cachedButton=frame;break end
end
local inventoryWindow
for _,frame in ipairs(frames) do if frame.name=='ArmoryInventoryWindow' then inventoryWindow=frame end end
assert(inventoryWindow and cachedButton)
local slotTexture
ns.ThemeManager={
 GetThemeTokens=function() return {background={.1,.2,.3,.9},card={.4,.5,.6,.8}} end,
 GetTextureForRole=function(_,role) assert(role=='inventory.slot.normal');return slotTexture end
}
ns.InventoryWindow:RefreshAppearance()
assert(inventoryWindow.backdropColor[1]==.1 and cachedButton.armoryBackground.colorTexture[1]==.4,
 'inventory window and slots must consume theme palette tokens')
slotTexture='Interface\\AddOns\\TestTheme\\slot.png'
ns.InventoryWindow:RefreshAppearance()
assert(cachedButton.armoryBackground.texture==slotTexture, 'inventory slots must consume the optional texture role')
combat=true
slotTexture=nil
ns.InventoryWindow:RefreshAppearance()
assert(cachedButton.armoryBackground.texture~=nil, 'appearance changes must defer in combat')
combat=false
for _,frame in ipairs(frames) do
 if frame.events and frame.events.PLAYER_REGEN_ENABLED and frame.scripts.OnEvent then
  frame.scripts.OnEvent(frame,'PLAYER_REGEN_ENABLED')
 end
end
assert(cachedButton.armoryBackground.colorTexture[1]==.4,
 'deferred theme changes must apply after combat')
ns.ThemeManager=nil
ns.InventoryWindow:RefreshAppearance()
assert(cachedButton.armoryBackground.colorTexture[1]==.08,
 'missing theme manager must preserve the existing slot fallback')
local tooltipLines={}
GameTooltip={
 SetOwner=function() end,
 SetHyperlink=function(_,link) tooltipLines[#tooltipLines+1]=link end,
 AddLine=function(_,line) tooltipLines[#tooltipLines+1]=line end,
 Hide=function() end,
 Show=function() end,
 IsShown=function() return true end,
}
cachedButton.item.link='item:123'
cachedButton.armoryIndicatorDetails='Quest'
cachedButton.scripts.OnEnter(cachedButton)
assert(tooltipLines[1]=='item:123' and tooltipLines[2]=='Cached inventory - may be outdated'
 and tooltipLines[3]=='Indicators: Quest',
 'cached tooltips must retain native item data, safety warning and indicators')
assert(ns.JunkManager:SetProtected(cachedButton.item.id,true))
tooltipLines={}
cachedButton.scripts.OnEnter(cachedButton)
assert(table.concat(tooltipLines,'\n'):find('Protected from automatic selling',1,true),
 'item protection must be visible in the tooltip')
local tooltip=GameTooltip
GameTooltip=nil
cachedButton.scripts.OnEnter(cachedButton)
cachedButton.scripts.OnLeave(cachedButton)
GameTooltip=tooltip
cachedButton.item.link=nil
ns.InventoryWindow:Build()
ns.InventoryWindow:Refresh(true)
assert(cachedButton.hookCounts.OnEnter==1,'repeated initialization must not duplicate item tooltip hooks')
local oldInfo,oldQuality=C_Item.GetItemInfo,cachedButton.item.quality
local tooltipItemID=cachedButton.item.id
local metadataReady=false
C_Item.GetItemInfo=function(id)
 if id=='item:'..tooltipItemID and not metadataReady then return nil end
 if id=='item:'..tooltipItemID then
  return 'Item',id,0,1,1,'Misc','Junk',20,'',1,125
 end
 return oldInfo(id)
end
C_Item.RequestLoadItemDataByID=function() end
cachedButton.item.link='item:'..tooltipItemID
cachedButton.item.quality=0
local tooltipItem=cachedButton.item
ns.InventoryWindow:Refresh(true)
for _,frame in ipairs(frames) do
 if frame.item==tooltipItem and frame.shown then cachedButton=frame end
end
cachedButton.mouseOver=true
local oldCapture,tooltipCaptureCount=ns.InventoryData.Capture,0
ns.InventoryData.Capture=function(self,...)
 tooltipCaptureCount=tooltipCaptureCount+1
 return oldCapture(self,...)
end
tooltipLines={}
cachedButton.scripts.OnEnter(cachedButton)
assert(table.concat(tooltipLines,'\n'):find('Vendor value: Unknown',1,true))
metadataReady=true
tooltipLines={}
for _,frame in ipairs(frames) do
 if frame.events and frame.events.ITEM_DATA_LOAD_RESULT and frame.scripts.OnEvent then
  frame.scripts.OnEvent(frame,'ITEM_DATA_LOAD_RESULT',tooltipItemID,true)
 end
end
assert(table.concat(tooltipLines,'\n'):find('Vendor value per item: 0g 1s 25c',1,true),
 'loaded item data must refresh the visible tooltip')
assert(tooltipCaptureCount==0,'vendor metadata completion must not rescan the bags')
ns.InventoryData.Capture=oldCapture
C_Item.GetItemInfo=oldInfo
tooltipItem.quality=oldQuality
cachedButton.mouseOver=false
tooltipItem.link=nil
ns.ItemClassification:Invalidate(tooltipItemID)
ns.InventoryWindow:Refresh(true)
equipped[1]={id=2,name='Unique helm',link='item:2',quality=2,count=1,equipped=true,equipmentSlot=1}
captureSuccess=true
ns.InventoryWindow:Refresh(false)
local equippedButton,bagButton
for _,frame in ipairs(frames) do
 if frame.shown and frame.item==equipped[1] then equippedButton=frame end
 if frame.shown and frame.item==items[1] then bagButton=frame end
end
assert(equippedButton and equippedButton.kind=='Button' and not equippedButton.scripts.OnClick,
 'equipped items must use a read-only button, not a bag-item action')
assert(bagButton and bagButton.kind=='ItemButton',
 'equipped items must not replace the live bag button pool')
local tooltipEquipmentSlot
GameTooltip.SetInventoryItem=function(_,unit,slot) assert(unit=='player');tooltipEquipmentSlot=slot end
tooltipLines={}
equippedButton.scripts.OnEnter(equippedButton)
assert(tooltipEquipmentSlot==1 and table.concat(tooltipLines,' '):find('Equipped gear (read-only)',1,true)
 and not table.concat(tooltipLines,' '):find('Cached inventory',1,true),
 'current equipped gear must use the live equipment tooltip')
equippedButton.armoryLiveSnapshot=false
tooltipEquipmentSlot=nil
tooltipLines={}
equippedButton.scripts.OnEnter(equippedButton)
assert(tooltipEquipmentSlot==nil and table.concat(tooltipLines,' '):find('Cached inventory',1,true),
 'stale equipment must use its cached hyperlink instead of the current equipment slot')
equippedButton.armoryLiveSnapshot=true
local equipmentSearch
for _,frame in ipairs(frames) do
 if frame.kind=='EditBox' and frame.scripts.OnTextChanged then equipmentSearch=frame;break end
end
equipmentSearch:SetText('unique helm')
equipmentSearch.scripts.OnTextChanged(equipmentSearch)
local equipmentMatches=0
for _,frame in ipairs(frames) do
 if frame.shown and frame.item then
  assert(frame.item==equipped[1], 'equipment search must filter bag items')
  equipmentMatches=equipmentMatches+1
 end
end
assert(equipmentMatches==1, 'equipment search must show the matching equipped item once')
equipmentSearch:SetText('')
equipmentSearch.scripts.OnTextChanged(equipmentSearch)
local previousEquipment=equipped[1]
equipped[1]=nil
captureSuccess=false
ns.InventoryWindow:Refresh(false)
assert(not equippedButton.shown or equippedButton.item~=previousEquipment,
 'removed equipped gear must not leave a stale item visible')
local handle
for _,frame in ipairs(frames) do
 if frame.parent and frame.parent.name=='ArmoryInventoryWindow'
  and frame.scripts.OnMouseDown and frame.scripts.OnUpdate then handle=frame;break end
end
assert(handle)
handle.scripts.OnMouseDown(handle,'LeftButton')
scroll:SetSize(900,1000)
handle.scripts.OnUpdate(handle,.11)
headers=subgroupHeaders()
assert(headers.Dragonflight.points[1][5]~=headers['The War Within'].points[1][5],
 'height-only resizing should reflow compact groups')
handle.scripts.OnMouseUp(handle,'LeftButton')
scroll:SetSize(220,300)
ns.InventoryWindow:Refresh(true)
headers=subgroupHeaders()
assert(headers.Dragonflight.points[1][5]~=headers.Shadowlands.points[1][5],
 'narrow layout should reflow expansion groups vertically')
headers.Dragonflight.scripts.OnClick(headers.Dragonflight)
assert(ns.InventoryCategories:IsSubgroupCollapsed('Armor','Dragonflight'))
assert(not ns.InventoryCategories:IsSubgroupCollapsed('Armor','Shadowlands'))

assert(ns.InventoryCategories:SetSubgroupCollapsed('Armor','Dragonflight',false))
assert(ns.InventoryCategories:SetLayoutOption('layoutMode','rows'))
for i=#items,1,-1 do items[i]=nil end
for i=1,12 do
 items[i]={id=1,name='Row item '..i,quality=2,count=1,bag=0,slot=i}
end
scroll:SetSize(220,100)
ns.InventoryWindow:Refresh(true)
assert(scroll.ScrollBar.shown, 'overflowing rows should show the scrollbar')
local positions={}
for _,frame in ipairs(frames) do
 if frame.item and frame.shown then positions[frame.item.slot]=frame.points[1] end
end
assert(positions[1] and positions[2] and positions[6] and positions[12])
assert(positions[1][5]==positions[2][5] and positions[2][4]>positions[1][4],
 'rows should flow horizontally before wrapping')
assert(positions[6][5]<positions[1][5], 'rows should wrap when the viewport is full')
headers=subgroupHeaders()
headers.Shadowlands.scripts.OnClick(headers.Shadowlands)
assert(not scroll.ScrollBar.shown, 'collapsing a subgroup should reclaim scrollbar space')
headers=subgroupHeaders()
headers.Shadowlands.scripts.OnClick(headers.Shadowlands)
assert(scroll.ScrollBar.shown, 'expanding a subgroup should restore the scrollbar')
scroll.offset=50
local search
for _,frame in ipairs(frames) do
 if frame.kind=='EditBox' and frame.scripts.OnTextChanged then search=frame;break end
end
assert(search)
search:SetText('no matching item')
search.scripts.OnTextChanged(search)
assert(not scroll.ScrollBar.shown and scroll.offset==0,
 'filtering to no matches should hide the scrollbar and clear its offset')
search:SetText('')
search.scripts.OnTextChanged(search)
assert(scroll.ScrollBar.shown, 'clearing search should restore the scrollbar')
scroll:SetSize(900,1000)
ns.InventoryWindow:Refresh(true)
assert(not scroll.ScrollBar.shown, 'a larger viewport should hide the scrollbar')

assert(ns.InventoryCategories:SetLayoutOption('categoryPresentation','expansion'))
for i=#items,1,-1 do items[i]=nil end
items[1]={id=4,name='Herb',quality=3,count=1,bag=0,slot=1}
items[2]={id=5,name='Cloth',quality=2,count=1,bag=0,slot=2}
ns.InventoryWindow:Refresh(true)
local function findHeader(category,subgroup)
 for _,frame in ipairs(frames) do
  if frame.shown and frame.categoryName==category and frame.subgroupName==subgroup then return frame end
 end
end
local parent=findHeader('Crafting')
local herbs=findHeader('Crafting / Herbs')
local cloth=findHeader('Crafting / Cloth')
assert(parent and herbs and cloth, 'parent and child category headers should be rendered')
assert(findHeader('Crafting / Herbs','Unknown'), 'hierarchy expansion supplies the default grouping')
assert(ns.InventoryCategories:SetPreviewGroupBy('Crafting / Herbs','None'))
ns.InventoryWindow:Refresh(true)
assert(findHeader('Crafting / Herbs') and not findHeader('Crafting / Herbs','Unknown'),
 'explicit None must override the hierarchy expansion default')
ns.InventoryCategories:DiscardPreview()
ns.InventoryWindow:Refresh(true)
assert(findHeader('Crafting / Herbs','Unknown'), 'cancel must restore the hierarchy default')
assert(ns.InventoryCategories:SetPreviewGroupBy('Crafting / Herbs','None'))
ns.InventoryCategories:ApplyPreview()
ns.InventoryWindow:Refresh(true)
assert(not findHeader('Crafting / Herbs','Unknown'), 'applied None must remain effective')
local reloadedGrouping={ProfileManager={GetActiveProfileName=function() return 'Tester' end}}
assert(loadfile('Modules/Bags/InventoryCategories.lua'))('ArmoryPrototype',reloadedGrouping)
local savedGrouping,explicitGrouping=reloadedGrouping.InventoryCategories:GetGroupBy('Crafting / Herbs')
assert(savedGrouping=='None' and explicitGrouping, 'applied None must survive reload')
ArmoryPrototypeDB.inventoryUI.profileGroups.Tester['Crafting / Herbs']=nil
ns.InventoryWindow:Refresh(true)
parent=findHeader('Crafting')
herbs=findHeader('Crafting / Herbs')
cloth=findHeader('Crafting / Cloth')
local visible=0
for _,frame in ipairs(frames) do if frame.item and frame.shown then visible=visible+1 end end
assert(visible==2, 'hierarchical rows must render each item once')
herbs.scripts.OnClick(herbs)
visible=0
for _,frame in ipairs(frames) do if frame.item and frame.shown then visible=visible+1 end end
assert(visible==1 and ns.InventoryCategories:IsCollapsed('Crafting / Herbs'),
 'a child category must collapse independently')
parent=findHeader('Crafting')
parent.scripts.OnClick(parent)
visible=0
for _,frame in ipairs(frames) do if frame.item and frame.shown then visible=visible+1 end end
assert(visible==0 and ns.InventoryCategories:IsCollapsed('Crafting'),
 'collapsing a parent must hide its descendants')

local allItemsButton
for _,frame in ipairs(frames) do if frame.mode=='unified' then allItemsButton=frame end end
assert(allItemsButton)
assert(ns.InventoryCategories:SetLayoutOption('allItemsGrouping','Quality'))
assert(ns.InventoryCategories:SetAllItemsGroupCollapsed('Quality','Rare',true))
allItemsButton.scripts.OnClick(allItemsButton)
assert(ns.InventoryCategories:GetViewMode()=='unified')
assert(ArmoryPrototypeDB.inventoryUI.profileLayouts.Tester.viewMode=='unified')
visible=0
for _,frame in ipairs(frames) do if frame.item and frame.shown then visible=visible+1 end end
assert(visible==2, 'All Items must ignore collapsed category state')
for _,grouping in ipairs({'Expansion','Quality','Type','Item Level','None'}) do
 assert(ns.InventoryCategories:SetLayoutOption('allItemsGrouping',grouping))
 ns.InventoryWindow:Refresh(true)
 visible=0
 local positions={}
 for _,frame in ipairs(frames) do
  assert(not (frame.shown and frame.allItemsGroup),
   'All Items must not render subgroup headers')
  if frame.item and frame.shown then
   visible=visible+1
   positions[frame.item.slot]=frame.points[1]
  end
 end
 assert(visible==2, grouping..' must display every item exactly once')
 assert(positions[1] and positions[2] and positions[1][5]==positions[2][5]
  and positions[1][4]<positions[2][4],
  grouping..' must preserve bag and slot order in a single group')
end
activeProfile='Other'
ns.InventoryWindow:ApplyLayoutSettings()
assert(ns.InventoryCategories:GetViewMode()=='category', 'view choice must follow the active profile')
activeProfile='Tester'
ns.InventoryWindow:ApplyLayoutSettings()
assert(ns.InventoryCategories:GetViewMode()=='unified', 'editable profile view choice must persist')
activeProfile='Default'
local savedDefault=ArmoryPrototypeDB.inventoryUI.profileLayouts.Default
assert(not ns.InventoryCategories:SetViewMode('triage'))
assert(ns.InventoryCategories:GetViewMode()=='category'
 and ArmoryPrototypeDB.inventoryUI.profileLayouts.Default==savedDefault,
 'retired views must be rejected without writing the protected profile')
assert(not ns.InventoryCategories:SetViewMode('unified'))
assert(ns.InventoryCategories:GetViewMode()=='unified'
 and ArmoryPrototypeDB.inventoryUI.profileLayouts.Default==savedDefault,
 'Default may change view for the session without writing its protected profile')
activeProfile='Tester'
local savedMode=ArmoryPrototypeDB.inventoryUI.profileLayouts.Tester.viewMode
ArmoryPrototypeDB.inventoryUI.profileLayouts.Tester.viewMode='triage'
assert(ns.InventoryCategories:GetViewMode()=='category'
 and ArmoryPrototypeDB.inventoryUI.profileLayouts.Tester.viewMode=='triage',
 'retired saved views must fall back without altering historical settings')
ArmoryPrototypeDB.inventoryUI.profileLayouts.Tester.viewMode=savedMode
local reloaded={ProfileManager={GetActiveProfileName=function() return 'Tester' end}}
assert(loadfile('Modules/Bags/InventoryCategories.lua'))('ArmoryPrototype',reloaded)
assert(loadfile('Modules/Bags/CategoryEngine.lua'))('ArmoryPrototype',reloaded)
assert(reloaded.InventoryCategories:GetViewMode()=='unified', 'view choice must survive reload')
items[1].id=1
items[2].id=2
assert(ns.InventoryCategories:SetLayoutOption('allItemsGrouping','Expansion'))
ns.InventoryWindow:Refresh(true)
local groups={}
for _,frame in ipairs(frames) do
 if frame.shown and frame.allItemsGroup then groups[frame.allItemsGroup]=true end
end
assert(not next(groups), 'saved expansion grouping must not split All Items')
search:SetText('Herb')
search.scripts.OnTextChanged(search)
visible=0
for _,frame in ipairs(frames) do if frame.item and frame.shown then visible=visible+1 end end
assert(visible==1, 'search must filter All Items without duplicates')
search:SetText('')
search.scripts.OnTextChanged(search)

local snapshot={capturedAt=12,money=20304,moneyCapturedAt=11,
 tabs={[9]={slots={[1]={id=3,name='Cached warband',count=1,quality=2}}}}}
ns.BankData={GetSnapshot=function() return snapshot end}
ns.ModuleManager={IsEnabled=function() return true end}
captureSuccess=true
local account,bind
for _,frame in ipairs(frames) do
 if frame.value=='View Account' then account=frame end
 if frame.name=='ArmoryInventoryBindButton' then bind=frame end
end
local function event(name)
 for _,frame in ipairs(frames) do
  if frame.events and frame.events[name] and frame.scripts.OnEvent then frame.scripts.OnEvent(frame,name) end
 end
end
local function openWarband()
 account.scripts.OnClick(account)
 local bank
 for _,frame in ipairs(frames) do
  if frame.parent and frame.parent.name=='ArmoryInventoryCharacterBrowser' and frame.value=='Bank' then bank=frame end
 end
 assert(bank)
 bank.scripts.OnClick(bank)
 local found=false
 for _,frame in ipairs(frames) do
  if frame.item and frame.shown and frame.item.name=='Cached warband' then
   found=true
   assert(frame.kind=='Button' and not frame.scripts.OnClick, 'cached slots must remain read-only')
  end
 end
 assert(found)
 local currency=false
 for _,frame in ipairs(frames) do if frame.value=='2g  3s  4c | recorded' then currency=true end end
 assert(currency, 'cached Warband currency and timestamp should be displayed')
end
assert(account and bind)
openWarband()
bind.scripts.OnClick(bind)
bind.scripts.OnClick(bind)
local live=false
for _,frame in ipairs(frames) do
 if frame.item and frame.shown and frame.item.name=='Herb' then live=frame.armoryLiveSnapshot end
end
assert(live, 'reopening via the inventory binding must select live character bags')
openWarband()
ns.InventoryWindow:Close()
event('BANKFRAME_OPENED')
live=false
for _,frame in ipairs(frames) do
 if frame.item and frame.shown and frame.item.name=='Herb' then live=frame.armoryLiveSnapshot end
end
assert(live, 'bank interaction must reopen live character bags, not the Warband snapshot')
assert(snapshot.money==20304 and snapshot.tabs[9].slots[1].name=='Cached warband')
ns.InventoryWindow:Open()
bind.scripts.OnClick(bind)
bind.scripts.OnClick(bind)
assert(ns.InventoryCategories:SetViewMode('category'))
ns.InventoryWindow:SyncViewMode()
local oldInstant,oldInfo=C_Item.GetItemInfoInstant,C_Item.GetItemInfo
local metadataReady=false
C_Item.GetItemInfoInstant=function(id)
 if id==999 and not metadataReady then return nil end
 return oldInstant(id)
end
C_Item.GetItemInfo=function(id)
 if id==999 and not metadataReady then return nil end
 return oldInfo(id)
end
items[1].id=999
items={items[1]}
ns.InventoryWindow:Refresh(true)
assert(ns.InventoryCategories:Classify(items[1])=='Unclassified')
local originalRefresh,refreshCount=ns.InventoryWindow.Refresh,0
local originalCapture,captureCount=ns.InventoryData.Capture,0
ns.InventoryData.Capture=function(self,...)
 captureCount=captureCount+1
 return originalCapture(self,...)
end
ns.InventoryWindow.Refresh=function(self,...)
 refreshCount=refreshCount+1
 return originalRefresh(self,...)
end
for _,frame in ipairs(frames) do
 if frame.events and frame.events.ITEM_DATA_LOAD_RESULT and frame.scripts.OnEvent then
  frame.scripts.OnEvent(frame,'ITEM_DATA_LOAD_RESULT',888,true)
 end
end
assert(refreshCount==0,'unrelated item metadata must not refresh category view')
metadataReady=true
for _,frame in ipairs(frames) do
 if frame.events and frame.events.ITEM_DATA_LOAD_RESULT and frame.scripts.OnEvent then
  frame.scripts.OnEvent(frame,'ITEM_DATA_LOAD_RESULT',999,true)
 end
end
assert(refreshCount>0,'item data completion must refresh the visible category view')
assert(captureCount==0,'item metadata completion must not scan the bags')
ns.InventoryWindow.Refresh=originalRefresh
ns.InventoryData.Capture=originalCapture
assert(ns.InventoryCategories:Classify(items[1])=='Armor')
local armorHeader,unclassifiedHeader=false,false
for _,frame in ipairs(frames) do
 if frame.shown and frame.categoryName=='Armor' then armorHeader=true end
 if frame.shown and frame.categoryName=='Unclassified' then unclassifiedHeader=true end
end
assert(armorHeader and not unclassifiedHeader,'loaded metadata must move the item out of Unclassified')
print('Inventory packing tests passed.')
