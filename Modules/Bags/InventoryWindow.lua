-- Armory Inventory Window: independent unified, categorized, and offline browsing.
local _,ns=...
local D,C=ns.InventoryData,ns.InventoryCategories
ns.InventoryWindow=ns.InventoryWindow or {}
local W=ns.InventoryWindow
local win,scroll,content,search,characterButton,modeButton,cleanupButton,gearButton,subtitle,currencyText,titleText
local liveSlots,cachedSlots,headers={},{},{}
local selectedTriageItem, selectedTriageButton
local vendorInfoPending = {}
local triageManagerButton
local liveBagParents={}
local browser, browserRows=nil,{}
local bagPanel, bagButtons=nil,{}
local selectedKey,mode,filter=nil,'category',''
local accountStorage='inventory'
local SIZE,GAP,COLS=36,4,11
local MIN_CATEGORY_WIDTH=180
local headerMeasure
local layoutApplyPending=false
local lastCaptureError
local lastCaptureSucceeded=false
local recentTimerDue
local function db()
 ArmoryPrototypeDB=ArmoryPrototypeDB or {}
 ArmoryPrototypeDB.inventoryUI=ArmoryPrototypeDB.inventoryUI or {mode='category',scale=1}
 return ArmoryPrototypeDB.inventoryUI
end
local function getAccountStorageItems(key)
 if not key or not ns.BankData or not ns.BankData.GetSnapshot then return {},nil end
 if key=='WARBAND' then
  local bankType=Enum and Enum.BankType and Enum.BankType.Account
  local snapshot=bankType and ns.BankData:GetSnapshot(bankType)
  if not snapshot then return {},nil end
  local items={}
  for tabID,tab in pairs(snapshot.tabs or {}) do
   for slot,item in pairs(tab.slots or {}) do
    local copy={}
    for field,value in pairs(item) do copy[field]=value end
    copy.bag=tabID;copy.slot=slot;copy.identity='warband:'..tostring(tabID)..':'..tostring(slot)
    copy.offline=true
    items[#items+1]=copy
   end
  end
  table.sort(items,function(a,b) if a.bag~=b.bag then return a.bag<b.bag end return a.slot<b.slot end)
  return items,snapshot
 end
 local snapshot=ns.BankData:GetCharacterSnapshot(key)
 if not snapshot then return {},nil end
 local items={}
 for tabID,tab in pairs(snapshot.tabs or {}) do
  for slot,item in pairs(tab.slots or {}) do
   local copy={}
   for field,value in pairs(item) do copy[field]=value end
   copy.bag=tabID;copy.slot=slot;copy.identity='bank:'..tostring(key)..':'..tostring(tabID)..':'..tostring(slot)
   copy.offline=true
   items[#items+1]=copy
  end
 end
 table.sort(items,function(a,b) if a.bag~=b.bag then return a.bag<b.bag end return a.slot<b.slot end)
 return items,snapshot
end
local function syncSettingsDimensions(width,height)
 local settingsFrame=ns.settingsWindow
 if settingsFrame and settingsFrame.SyncInventoryLayoutDimensions then
  settingsFrame:SyncInventoryLayoutDimensions(width,height)
 end
end
local function accent()
 if ns.GetAccentColor then
  local r,g,b=ns.GetAccentColor()
  if type(r)=='number' and not (issecretvalue and issecretvalue(r)) then return r,g,b end
 end
 return .86,.67,.32
end
local function text(parent,str,size)
 local f=parent:CreateFontString(nil,'OVERLAY','GameFontNormal')
 f:SetFont(STANDARD_TEXT_FONT,size or 12,'OUTLINE');f:SetText(str or '')
 return f
end
local function lowerItemName(item)
 local name=item and item.name
 if issecretvalue and issecretvalue(name) then return '' end
 return type(name)=='string' and string.lower(name) or ''
end
local function moneyText(value)
 if type(GetMoneyString)=='function' then return GetMoneyString(value) end
 return ('%dg %ds %dc'):format(math.floor(value/10000),math.floor((value%10000)/100),value%100)
end
local function getVendorPrice(item)
 if ns.ItemValue and ns.ItemValue.GetVendorPrice then
  local value=ns.ItemValue:GetVendorPrice(item)
  if value~=nil then return value end
 end
 if not item then return nil end
 local itemID=item.id
 local itemInfo=item.link or itemID
 if itemInfo==nil or (issecretvalue and issecretvalue(itemInfo)) then return nil end
 local getItemInfo=C_Item and C_Item.GetItemInfo or GetItemInfo
 if type(getItemInfo)~='function' then return nil end
 local ok,price=pcall(function()
  return select(11,getItemInfo(itemInfo))
 end)
 if ok and type(price)=='number' and not (issecretvalue and issecretvalue(price)) then
  if type(itemID)=='number' and not (issecretvalue and issecretvalue(itemID)) then
   vendorInfoPending[itemID]=nil
  end
  return price
 end
 local itemAPI=C_Item
 if type(itemID)=='number' and not (issecretvalue and issecretvalue(itemID))
  and itemID>0 and itemAPI and type(itemAPI.RequestLoadItemDataByID)=='function'
  and not vendorInfoPending[itemID] then
  vendorInfoPending[itemID]=true
  if not pcall(itemAPI.RequestLoadItemDataByID,itemID) then
   vendorInfoPending[itemID]='failed'
   print('Armory: Could not request vendor information for item '..itemID..'.')
  end
 end
 return nil
end
local function addVendorTooltipDetails(item,price)
 if price==nil then
  GameTooltip:AddLine('Vendor value: Unknown',.75,.75,.75)
  return
 end
 GameTooltip:AddLine('Vendor value per item: '..moneyText(price),.75,.75,.75)
 local count=item.count
 if type(count)=='number' and not (issecretvalue and issecretvalue(count)) and count>1 then
  GameTooltip:AddLine('Vendor value per stack: '..moneyText(price*count),.75,.75,.75)
 end
end
local function addTriageTooltipDetails(button)
 local item=button.item
 if not item or not ns.Triage then return end
 getVendorPrice(item)
 local evaluation=ns.Triage:Evaluate(item)
 local recommendation=evaluation.state
 local protected=ns.Triage:IsProtected(item)
 local manual=ns.Triage:GetManual(item)
 GameTooltip:AddLine(' ')
 GameTooltip:AddLine('Armory Triage: '..recommendation,1,.67,.32)
 GameTooltip:AddLine('Binding: '..(item.bindStatus or 'Unknown'),.75,.75,.75)
 addVendorTooltipDetails(item,evaluation.vendorPrice)
 if evaluation.auction then
  local valueText=type(GetMoneyString)=='function' and GetMoneyString(evaluation.auction.price) or tostring(evaluation.auction.price)
  GameTooltip:AddLine('Auction estimate: '..valueText..' ('..evaluation.auction.source..')',.75,.75,.75)
 else
  GameTooltip:AddLine('Auction estimate: '..(evaluation.auctionEligible and 'No provider data' or 'Unknown eligibility'),.75,.75,.75)
 end
 if ns.Triage.IsPossibleDisenchant then
  GameTooltip:AddLine('Disenchant: '..(ns.Triage:IsPossibleDisenchant(item) and 'Possible' or 'Not identified'),.75,.75,.75)
 end
 GameTooltip:AddLine('Protection: '..(protected and 'Protected' or 'Not protected'),.75,.75,.75)
 GameTooltip:AddLine('Manual: '..(manual or 'Automatic'),.75,.75,.75)
 if evaluation.activeQuest then
  GameTooltip:AddLine('Quest: Active requirement',1,.78,.42)
 elseif #evaluation.questAssociations>0 then
  GameTooltip:AddLine('Quest: '..#evaluation.questAssociations..' known association(s)',1,.78,.42)
 else
  GameTooltip:AddLine('Quest: No verified association',.75,.75,.75)
 end
 if evaluation.reservation then
  GameTooltip:AddLine('Crafting reservation: '..evaluation.reservation,.75,.75,.75)
 end
 if #evaluation.professionUses>0 then
  GameTooltip:AddLine('Profession: Used by '..evaluation.professionUses[1].profession,.75,.75,.75)
 end
 if evaluation.collection.status~='UNKNOWN' then
  GameTooltip:AddLine('Collection: '..evaluation.collection.status..' '..(evaluation.collection.kind or ''),.75,.75,.75)
 end
 if evaluation.counts and evaluation.counts.total>0 then
  GameTooltip:AddLine('Account copies: '..evaluation.counts.total..' ('..evaluation.counts.live..' live, '..evaluation.counts.cached..' cached)',.75,.75,.75)
 end
 if evaluation.note then
  GameTooltip:AddLine('Personal note: '..evaluation.note,.86,.79,.62)
 end
 local shown=0
 for _,reason in ipairs(evaluation.reasons) do
  if reason.code~='personal-note' and reason.code~='vendor-value' and reason.code~='account-count' then
   GameTooltip:AddLine('Reason: '..reason.text,.78,.77,.70)
   shown=shown+1
   if shown>=4 then break end
  end
 end
 if item.offline then
  GameTooltip:AddLine('Cached item - may be outdated',1,.7,.3)
 end
end
local function refreshTriageTooltip(itemID)
 local button=selectedTriageButton
 if not button or not button:IsShown() or not button:IsMouseOver()
  or not button.item or button.item.id~=itemID
  or not GameTooltip or not GameTooltip:IsShown() then
  return
 end
 GameTooltip:Hide()
 GameTooltip:SetOwner(button,'ANCHOR_RIGHT')
 if button.item.link and GameTooltip.SetHyperlink then
  GameTooltip:SetHyperlink(button.item.link)
 else
  GameTooltip:SetText(button.item.name or 'Item')
 end
 if mode=='triage' then
  addTriageTooltipDetails(button)
 elseif not (issecretvalue and issecretvalue(button.item.quality)) and button.item.quality==0 then
  addVendorTooltipDetails(button.item,getVendorPrice(button.item))
 end
 GameTooltip:Show()
end
local function resetNewItemVisuals(button)
 if button.NewItemTexture then button.NewItemTexture:Hide() end
 if button.BattlepayItemTexture then
  button.BattlepayItemTexture:Hide()
 end
 if button.newitemglowAnim then button.newitemglowAnim:Stop() end
 if button.flashAnim then button.flashAnim:Stop() end
end
local function getLiveBagParent(bagID)
 local parent=liveBagParents[bagID]
 if not parent then
  parent=CreateFrame('Frame',nil,content)
  parent:SetID(bagID)
  parent:SetSize(1,1)
  parent:Show()
  liveBagParents[bagID]=parent
 end
 return parent
end
local function makeSlot(live,item)
 local b
 if live then
  b=CreateFrame('ItemButton',nil,getLiveBagParent(item.bag),'ContainerFrameItemButtonTemplate')
 else
  b=CreateFrame('Button',nil,content)
 end
 b:SetSize(SIZE,SIZE)
 local bg=b:CreateTexture(nil,'BACKGROUND');bg:SetAllPoints();bg:SetColorTexture(.08,.09,.11,.96)
 local icon=b.icon
 if not icon then
  icon=b:CreateTexture(nil,'ARTWORK')
 end
 icon:ClearAllPoints()
 icon:SetPoint('TOPLEFT',b,'TOPLEFT',2,-2)
 icon:SetPoint('BOTTOMRIGHT',b,'BOTTOMRIGHT',-2,2)
 local armoryCountText=text(b,'',10);armoryCountText:SetPoint('BOTTOMRIGHT',-2,2)
 local border=CreateFrame('Frame',nil,b,'BackdropTemplate');border:SetAllPoints()
 border:SetBackdrop({edgeFile='Interface\\Tooltips\\UI-Tooltip-Border',edgeSize=9})
 b.icon=icon;b.armoryCountText=armoryCountText;b.border=border
 local recentBorder=CreateFrame('Frame',nil,b,'BackdropTemplate')
 recentBorder:SetPoint('TOPLEFT',b,'TOPLEFT',3,-3)
 recentBorder:SetPoint('BOTTOMRIGHT',b,'BOTTOMRIGHT',-3,3)
 recentBorder:SetBackdrop({edgeFile='Interface\\Tooltips\\UI-Tooltip-Border',edgeSize=5})
 recentBorder:SetBackdropBorderColor(1,.8,.2,1);recentBorder:Hide()
 local recentLabel=text(b,'NEW',9);recentLabel:SetPoint('TOPLEFT',4,-4)
 recentLabel:SetJustifyH('LEFT');recentLabel:SetWordWrap(false)
 recentLabel:SetTextColor(1,.85,.25);recentLabel:Hide()
 b.armoryRecentBorder=recentBorder;b.armoryRecentLabel=recentLabel
 local indicators=text(b,'',9);indicators:SetPoint('BOTTOMLEFT',3,3)
 indicators:SetJustifyH('LEFT');indicators:SetWordWrap(false)
 b.armoryIndicators=indicators
 if not live then
  b:SetScript('OnEnter',function(self)
   if not self.item then return end
   GameTooltip:SetOwner(self,'ANCHOR_RIGHT')
   if self.item.link and GameTooltip.SetHyperlink then GameTooltip:SetHyperlink(self.item.link)
   else GameTooltip:AddLine(self.item.name or 'Cached item') end
   GameTooltip:AddLine('Cached inventory - may be outdated',1,.7,.3)
   GameTooltip:Show()
  end)
  b:SetScript('OnLeave',function()GameTooltip:Hide()end)
 end
 if b.HookScript and not b._armoryTriageEnterHook then
  b._armoryTriageEnterHook=true
  b:HookScript('OnEnter',function(self)
   if not self.item then return end
   selectedTriageButton=self
   if mode=='triage' and ns.Triage then
    selectedTriageItem=self.item
    addTriageTooltipDetails(self)
   elseif not (issecretvalue and issecretvalue(self.item.quality)) and self.item.quality==0 then
    addVendorTooltipDetails(self.item,getVendorPrice(self.item))
   end
   if self.armoryIndicatorDetails and self.armoryIndicatorDetails~='' then
    GameTooltip:AddLine('Indicators: '..self.armoryIndicatorDetails,.85,.85,.85)
   end
   if ns.ItemLocations then
    local item=self.item
    local function live()
     return self.armoryLiveSnapshot and not (D.IsCapturePending and D:IsCapturePending())
    end
    ns.ItemLocations:Append(item,live(),function()
     if self.item==item and self:IsShown() and self:IsMouseOver() and GameTooltip:IsShown() then
      ns.ItemLocations:Append(item,live())
      GameTooltip:Show()
     end
    end)
   end
   if GameTooltip and GameTooltip:IsShown() then GameTooltip:Show() end
  end)
 end
 return b
end
local function getEmptyBagSlots()
 local empty={}
 if not C_Container or type(C_Container.GetContainerNumSlots)~='function' or type(C_Container.GetContainerItemInfo)~='function' then
  return empty
 end
 for bag=0,5 do
  local ok,count=pcall(C_Container.GetContainerNumSlots,bag)
  if ok and type(count)=='number' and not (issecretvalue and issecretvalue(count)) and count>0 then
   for slot=1,math.min(count,100) do
    local success,item=pcall(C_Container.GetContainerItemInfo,bag,slot)
    if success and not (issecretvalue and issecretvalue(item)) and item==nil then
     empty[#empty+1]={bag=bag,slot=slot}
    end
   end
  end
 end
 return empty
end
local function getHeader(i)
 if headers[i] then return headers[i] end
 local f=CreateFrame('Button',nil,content);f:SetSize(445,24)
 f:RegisterForClicks('LeftButtonUp')
 f:SetScript('OnClick',function(self)
  if self.allItemsGroup then
   local grouping=self.allItemsGrouping
   C:SetAllItemsGroupCollapsed(grouping,self.allItemsGroup,
    not C:IsAllItemsGroupCollapsed(grouping,self.allItemsGroup))
   W:Refresh(true)
   return
  end
  local name=self.categoryName
  if not name or not C.SetCollapsed then return end
  if self.subgroupName then
   C:SetSubgroupCollapsed(name,self.subgroupName,not C:IsSubgroupCollapsed(name,self.subgroupName))
  else
   C:SetCollapsed(name,not C:IsCollapsed(name))
  end
  W:Refresh(true)
 end)
 f:SetScript('OnEnter',function(self)
  if not self.categoryName then return end
  GameTooltip:SetOwner(self,'ANCHOR_RIGHT')
  local collapsed=self.subgroupName and C:IsSubgroupCollapsed(self.categoryName,self.subgroupName)
   or not self.subgroupName and C:IsCollapsed(self.categoryName)
  GameTooltip:AddLine(collapsed and 'Click to expand' or 'Click to collapse')
  GameTooltip:Show()
 end)
 f:SetScript('OnLeave',function() GameTooltip:Hide() end)
 local label=text(f,'',13);label:SetPoint('LEFT',4,0)
 local r,g,b=accent();label:SetTextColor(r,g,b)
 local line=f:CreateTexture(nil,'BACKGROUND');line:SetPoint('BOTTOMLEFT');line:SetPoint('BOTTOMRIGHT');line:SetHeight(1);line:SetColorTexture(r,g,b,.45)
 f.label=label;headers[i]=f;return f
end
local function headerRequiredWidth(label,hasAction)
 if not headerMeasure then
  headerMeasure=text(content,'',13)
  headerMeasure:Hide()
 end
 headerMeasure:SetText(label or '')
 return math.ceil(headerMeasure:GetStringWidth()+12+(hasAction and 24 or 0))
end
function W:Refresh(reflowOnly, captureCurrent)
 if not win or not win:IsShown() then return end
 if InCombatLockdown and InCombatLockdown() then return end
 local layout=C:GetLayoutSettings()
 local density=layout.density=='compact' and .5 or (layout.density=='expanded' and 1.5 or 1)
 layout.itemPadding=math.floor(layout.itemPadding*density+.5)
 layout.horizontalSpacing=math.floor(layout.horizontalSpacing*density+.5)
 layout.verticalSpacing=math.floor(layout.verticalSpacing*density+.5)
 SIZE,GAP=layout.itemSize,layout.itemPadding
 local key=selectedKey or D:GetKey()
 local accountBankMode=accountStorage=='bank'
  and selectedKey~=nil
  and (selectedKey=='WARBAND' or type(selectedKey)=='string')
 local current=not accountBankMode and key==D:GetKey()
 local snapshot
 local items
 local capturePending=D.IsCapturePending and D:IsCapturePending()
 if current and not reflowOnly and (captureCurrent~=false or capturePending) then
  local captured,reason=D:Capture()
  lastCaptureSucceeded=captured==true
  if lastCaptureSucceeded then
   lastCaptureError=nil
  else
   lastCaptureError=reason or 'unknown'
  end
  capturePending=D.IsCapturePending and D:IsCapturePending() or false
 end
 local liveSnapshot=current and lastCaptureSucceeded and not capturePending
 if accountBankMode then
  items,snapshot=getAccountStorageItems(selectedKey=='WARBAND' and 'WARBAND' or selectedKey)
 else
  items=D:GetItems(key)
 end
 local pendingItems=liveSnapshot and mode=='category' and layout.recentCategory and D:GetNewItems(key) or {}
 local recentByIdentity={}
 if liveSnapshot and (layout.recentLabels or layout.recentHighlight) then
  local recentItems,expiry=D:GetNewItems(key,layout.recentDuration)
  for _,item in ipairs(recentItems) do
   if not (issecretvalue and issecretvalue(item.identity)) and type(item.identity)=='string' then
    recentByIdentity[item.identity]=true
   end
  end
  if expiry and (not recentTimerDue or expiry<recentTimerDue)
   and C_Timer and type(C_Timer.After)=='function' and type(time)=='function' then
   recentTimerDue=expiry
   local due=expiry
   C_Timer.After(math.max(.1,due-time()),function()
    if recentTimerDue~=due then return end
    recentTimerDue=nil
    W:Refresh(false,false)
   end)
  end
 end
 local matches=C.CompileSearch and C:CompileSearch(filter) or function(item)
  return filter=='' or lowerItemName(item):find(filter,1,true)~=nil
 end
 local indicatorsEnabled=layout.indicatorItemLevel or layout.indicatorBoe or layout.indicatorBoa
  or layout.indicatorWarbound or layout.indicatorQuest or layout.indicatorJunk
 local getIndicators=indicatorsEnabled and C.CompileIndicators and C:CompileIndicators(layout)
 local pendingByIdentity,newItems={},{}
 for _,item in ipairs(pendingItems) do
  if not (issecretvalue and issecretvalue(item.identity)) and type(item.identity)=='string' then
   pendingByIdentity[item.identity]=true
   if matches(item) then newItems[#newItems+1]=item end
  end
 end
 local found={}
 for _,item in ipairs(items) do
  local isPending=false
  if not (issecretvalue and issecretvalue(item.identity)) and type(item.identity)=='string' then
   isPending=pendingByIdentity[item.identity]==true
  end
  if not isPending and matches(item) then
   found[#found+1]=item
  end
 end
 local groups={}
 local order
 if mode=='category' then
  groups=C:Group(found)
  order=C:GetOrder()
 elseif mode=='triage' then
  groups=ns.Triage and ns.Triage:Group(found) or {REVIEW=found}
  order=ns.Triage and ns.Triage.categories or {'REVIEW'}
 else
  groups={Unified=found}
  order={'Unified'}
 end
 local function renderContent(width)
  local viewportWidth=math.max(1,width)
  local itemCell=SIZE+GAP
  COLS=math.max(1,math.floor((viewportWidth+GAP)/itemCell))
  content:SetWidth(viewportWidth)
  local y,used,headerCount=0,0,0
  local function drawHeader(label,x,top,width,indent)
   headerCount=headerCount+1
   local h=getHeader(headerCount);h:ClearAllPoints()
   h:SetSize(math.max(1,width-(indent or 0)),24)
   h:SetPoint('TOPLEFT',content,'TOPLEFT',x+(indent or 0),-top)
   h.label:SetText(label);h:Show()
   h.categoryName=nil
   h.subgroupName=nil
   h.allItemsGroup=nil
   h.allItemsGrouping=nil
   if h.clearButton then h.clearButton:Hide() end
   return h
  end
  local function drawNewItemsHeader(label,x,top,width)
   local h=drawHeader(label,x,top,width)
   if not h.clearButton then
    h.clearButton=CreateFrame('Button',nil,h)
    h.clearButton:SetSize(20,20)
    local icon=h.clearButton:CreateTexture(nil,'ARTWORK')
    icon:SetAllPoints()
    icon:SetTexture('Interface\\Buttons\\UI-RefreshButton')
    h.clearButton:SetScript('OnEnter',function(self)
     GameTooltip:SetOwner(self,'ANCHOR_RIGHT')
     GameTooltip:AddLine('Acknowledge New Items')
     GameTooltip:Show()
    end)
    h.clearButton:SetScript('OnLeave',function() GameTooltip:Hide() end)
    h.clearButton:SetScript('OnClick',function()
     if not D:AcknowledgeNewItems(D:GetKey()) then
      print('Armory: Could not clear tracked new items.')
      return
     end
     W:Refresh()
    end)
   end
   h.clearButton:ClearAllPoints()
   h.clearButton:SetPoint('RIGHT',h,'RIGHT',-4,0)
   h.clearButton:Show()
  end
  local function drawItems(list,x,top,columns)
   for i,item in ipairs(list) do
    used=used+1
    local pool=liveSnapshot and liveSlots or cachedSlots
    local b=pool[used]
    if not b then b=makeSlot(liveSnapshot,item);pool[used]=b end
    if liveSnapshot then
     resetNewItemVisuals(b)
     local parent=getLiveBagParent(item.bag)
     if b:GetParent()~=parent then b:SetParent(parent) end
     parent:SetID(item.bag)
     b:SetID(item.slot)
    end
    b:SetSize(SIZE,SIZE)
    local normalTexture=b:GetNormalTexture()
    if normalTexture then
     normalTexture:SetShown(SIZE<=48)
    end
    b.item=item;b.armoryLiveSnapshot=liveSnapshot;b.icon:SetTexture(item.icon or 134400)
    local n=item.count
    b.armoryCountText:SetText(type(n)=='number' and n>1 and tostring(n) or '')
    local borderSize=math.max(1,math.floor(SIZE/4))
    if b.armoryBorderSize~=borderSize then
     b.border:SetBackdrop({edgeFile='Interface\\Tooltips\\UI-Tooltip-Border',edgeSize=borderSize})
     b.armoryBorderSize=borderSize
    end
    if liveSnapshot and type(SetItemButtonCount)=='function' then
     SetItemButtonCount(b,type(n)=='number' and n>1 and n or nil)
     if b.Count then b.Count:Hide() end
    end
    local colors=ITEM_QUALITY_COLORS
    local q=type(item.quality)=='number' and item.quality or 1
    local color=colors and colors[q]
    if layout.qualityBorders and q>=2 and color then
     b.border:SetBackdropBorderColor(color.r,color.g,color.b,.95)
    else
     b.border:SetBackdropBorderColor(.25,.25,.25,.35)
    end
    local recent=not (issecretvalue and issecretvalue(item.identity))
     and type(item.identity)=='string' and recentByIdentity[item.identity]==true
    b.armoryRecentLabel:SetShown(recent and layout.recentLabels)
    b.armoryRecentBorder:SetShown(recent and layout.recentHighlight)
    local level,flags,details
    if getIndicators then level,flags,details=getIndicators(item) end
    local fontSize=math.max(7,math.min(9,math.floor(SIZE/4)))
    b.armoryRecentLabel:SetFont(STANDARD_TEXT_FONT,fontSize,'OUTLINE')
    b.armoryIndicators:SetFont(STANDARD_TEXT_FONT,fontSize,'OUTLINE')
    b.armoryRecentLabel:SetWidth(math.max(1,SIZE-8))
    b.armoryIndicators:SetWidth(math.max(1,type(n)=='number' and n>1 and SIZE/2-4 or SIZE-6))
    local badge=flags and table.concat(flags,'') or ''
    b.armoryIndicators:SetText((level and tostring(level) or '')..badge)
    if level then table.insert(details,1,'Item level '..level) end
    b.armoryIndicatorDetails=details and table.concat(details,', ') or ''
    b:ClearAllPoints()
    b:SetPoint('TOPLEFT',content,'TOPLEFT',x+((i-1)%columns)*itemCell,-top-math.floor((i-1)/columns)*itemCell)
    b:Show()
   end
   return #list>0 and math.ceil(#list/columns)*itemCell+9 or 0
  end
  local blocks={}
  local function countLabel(label,count)
   return layout.showCategoryCounts and (label..'  ('..count..')') or label
  end
  if mode=='category' then
   if #pendingItems>0 then
    blocks[#blocks+1]={label=countLabel('New Items',#pendingItems),clear=true,sections={{items=newItems}}}
   end
   for _,name in ipairs(order) do
    local list=groups[name]
    if list and #list>0 and C:IsCollapsed(name) then
     blocks[#blocks+1]={label=countLabel('+ '..name,#list),category=name,sections={}}
    elseif list and #list>0 then
     local block={label=countLabel(name,#list),category=name,sections={}}
     local grouping=C:GetGroupBy(name)
     if layout.categoryPresentation=='expansion' and grouping=='None' then grouping='Expansion' end
     if grouping=='None' then
      block.sections[1]={items=list}
     else
      local subgroups,keys={},{}
      for _,item in ipairs(list) do
       local group=C:GroupKey(item,name,grouping) or 'Unknown'
       if not subgroups[group] then subgroups[group]={};keys[#keys+1]=group end
       subgroups[group][#subgroups[group]+1]=item
      end
      table.sort(keys)
      for _,group in ipairs(keys) do
       local collapsed=C:IsSubgroupCollapsed(name,group)
       block.sections[#block.sections+1]={
        label=countLabel((collapsed and '+ ' or '')..group,#subgroups[group]),
        indent=8,items=collapsed and {} or subgroups[group],category=name,subgroup=group
       }
      end
     end
     blocks[#blocks+1]=block
    end
   end
  elseif mode=='triage' then
   for _,name in ipairs(order) do
    local list=groups[name]
    if list and #list>0 then
     blocks[#blocks+1]={label=countLabel(name,#list),sections={{items=list}}}
    end
   end
  elseif #found>0 then
   local grouping=layout.allItemsGrouping
   if grouping=='None' then
    blocks[1]={unified=true,sections={{items=found}}}
   else
    local grouped,keys={},{}
    for _,item in ipairs(found) do
     local group=C:AllItemsGroupKey(item,grouping)
     if not grouped[group] then grouped[group]={};keys[#keys+1]=group end
     grouped[group][#grouped[group]+1]=item
    end
    table.sort(keys)
    for _,group in ipairs(keys) do
     local collapsed=C:IsAllItemsGroupCollapsed(grouping,group)
     blocks[#blocks+1]={
      label=countLabel((collapsed and '+ ' or '')..group,#grouped[group]),
      allItemsGroup=group,allItemsGrouping=grouping,
      sections={{items=collapsed and {} or grouped[group]}}
     }
    end
   end
  end
  if mode=='category' and layout.categoryPresentation~='flat' then
   local roots,byName,parents={},{},{}
   for _,block in ipairs(blocks) do
    local parent
    if block.category then parent=block.category:match('^(.-) / .+$') end
    if parent and C:CategoryExists(parent) then parents[parent]=true end
   end
   for _,block in ipairs(blocks) do
    local parent,child
    if block.category then parent,child=block.category:match('^(.-) / (.+)$') end
    if not parent and block.category and parents[block.category] then
     parent,child=block.category,'Other'
    end
    if parent and parents[parent] then
     local root=byName[parent]
     if not root then
      root={category=parent,children={},count=0}
      byName[parent]=root
      roots[#roots+1]=root
     end
     root.count=root.count+#groups[block.category]
     block.label=countLabel((C:IsCollapsed(block.category) and '+ ' or '')..child,#groups[block.category])
     if block.category==parent then block.category=nil end
     root.children[#root.children+1]=block
    else
     roots[#roots+1]=block
    end
   end
   for _,root in ipairs(roots) do
    if root.children then
     local collapsed=C:IsCollapsed(root.category)
     root.label=countLabel((collapsed and '+ ' or '')..root.category,root.count)
     if collapsed then root.children={} end
    end
   end
   blocks=roots
  end
  local prepareBlock
  prepareBlock=function(block)
   if block.children then
    local maxChildWidth=0
    for _,child in ipairs(block.children) do
     prepareBlock(child)
     maxChildWidth=math.max(maxChildWidth,child.width)
    end
    local childColumns=math.max(1,math.min(#block.children,
     math.ceil(math.sqrt(#block.children*viewportWidth/math.max(1,scroll:GetHeight())))))
    block.width=layout.layoutMode=='rows' and viewportWidth or math.min(viewportWidth,math.max(MIN_CATEGORY_WIDTH,
     headerRequiredWidth(block.label,false),childColumns*maxChildWidth+(childColumns-1)*layout.horizontalSpacing))
    block.childPositions,block.childHeight=C:PackCategoryBlocks(block.children,block.width,
     layout.horizontalSpacing,layout.verticalSpacing)
    block.height=27+block.childHeight
    return
   end
   local maxItems,requiredWidth=0,MIN_CATEGORY_WIDTH
   if block.label then requiredWidth=math.max(requiredWidth,headerRequiredWidth(block.label,block.clear)) end
   for _,section in ipairs(block.sections) do
    maxItems=math.max(maxItems,#section.items)
    if section.label then requiredWidth=math.max(requiredWidth,headerRequiredWidth(section.label,false)) end
   end
   local columns
   if block.unified or layout.layoutMode=='rows' then
    block.width=viewportWidth
    columns=COLS
   else
    columns=math.max(1,math.min(layout.itemsPerRow,math.ceil(maxItems/layout.preferredMaxCategoryRows)))
    if layout.layoutMode=='fixed' then
     local availableColumns=math.max(1,math.floor((viewportWidth+layout.horizontalSpacing)/(requiredWidth+layout.horizontalSpacing)))
     local fixedColumns=math.max(1,math.min(layout.fixedCategoryColumns,availableColumns))
     block.width=math.max(1,(viewportWidth-layout.horizontalSpacing*(fixedColumns-1))/fixedColumns)
    else
     requiredWidth=math.max(requiredWidth,columns*itemCell+8)
     block.width=math.min(viewportWidth,requiredWidth)
    end
    columns=math.max(1,math.min(columns,math.floor((block.width+GAP)/itemCell)))
   end
   block.columns=columns
   if layout.layoutMode=='compact' and #block.sections>1 then
    local sectionBlocks,maxSectionWidth={},0
    for index,section in ipairs(block.sections) do
     local sectionColumns=math.max(1,math.min(layout.itemsPerRow,math.ceil(#section.items/layout.preferredMaxCategoryRows)))
     local sectionWidth=math.max(MIN_CATEGORY_WIDTH,headerRequiredWidth(section.label or '',false),sectionColumns*itemCell+8)
     sectionWidth=math.min(viewportWidth,sectionWidth)
     sectionColumns=math.max(1,math.min(sectionColumns,math.floor((sectionWidth+GAP)/itemCell)))
     section.columns=sectionColumns
     section.width=sectionWidth
     section.height=27+(#section.items>0 and math.ceil(#section.items/sectionColumns)*itemCell+9 or 0)
     sectionBlocks[index]={width=section.width,height=section.height}
     maxSectionWidth=math.max(maxSectionWidth,section.width)
    end
    local viewportHeight=math.max(1,scroll:GetHeight())
    local sectionColumns=math.max(1,math.min(#block.sections,
     math.ceil(math.sqrt(#block.sections*viewportWidth/viewportHeight))))
    block.width=math.min(viewportWidth,math.max(requiredWidth,
     sectionColumns*maxSectionWidth+(sectionColumns-1)*layout.horizontalSpacing))
    block.sectionPositions,block.sectionHeight=C:PackCategoryBlocks(sectionBlocks,block.width,
     layout.horizontalSpacing,layout.verticalSpacing)
    block.height=(block.label and 27 or 0)+block.sectionHeight
    return
   end
   local height=block.label and 27 or 0
   for _,section in ipairs(block.sections) do
    if section.label then height=height+27 end
    if #section.items>0 then
     height=height+math.ceil(#section.items/columns)*itemCell+9
    end
   end
   block.height=height
  end
  local drawBlock
  drawBlock=function(block,x,top)
   local blockY=top
   if block.label then
    if block.clear then drawNewItemsHeader(block.label,x,blockY,block.width)
    else
     local header=drawHeader(block.label,x,blockY,block.width)
     header.categoryName=block.category
     header.allItemsGroup=block.allItemsGroup
     header.allItemsGrouping=block.allItemsGrouping
    end
    blockY=blockY+27
   end
   if block.children then
    for index,child in ipairs(block.children) do
     local position=block.childPositions[index]
     drawBlock(child,x+position.x,blockY+position.y)
    end
    return
   end
   for index,section in ipairs(block.sections) do
    local position=block.sectionPositions and block.sectionPositions[index]
    local sectionX=position and x+position.x or x
    local sectionY=position and blockY+position.y or blockY
    if section.label then
     local header=drawHeader(section.label,sectionX,sectionY,section.width or block.width,section.indent)
     header.categoryName=section.category
     header.subgroupName=section.subgroup
     sectionY=sectionY+27
    end
    local itemsHeight=drawItems(section.items,sectionX,sectionY,section.columns or block.columns)
    if not position then blockY=sectionY+itemsHeight end
   end
  end
  for _,block in ipairs(blocks) do prepareBlock(block) end
  if layout.layoutMode=='compact' then
   local positions,height=C:PackCategoryBlocks(blocks,viewportWidth,layout.horizontalSpacing,layout.verticalSpacing)
   for index,block in ipairs(blocks) do drawBlock(block,positions[index].x,positions[index].y) end
   y=height
  else
   local x,rowHeight=0,0
   for _,block in ipairs(blocks) do
    if x>0 and x+block.width>viewportWidth then
     y=y+rowHeight+layout.verticalSpacing
     x,rowHeight=0,0
    end
    drawBlock(block,x,y)
    rowHeight=math.max(rowHeight,block.height)
    x=x+block.width+layout.horizontalSpacing
   end
   if #blocks>0 then y=y+rowHeight end
  end
  if #blocks>0 then y=y+9 end
  if W.emptySummary then W.emptySummary:Hide() end
  if liveSnapshot and layout.showFreeSpace then
   local empty=getEmptyBagSlots()
   if #empty>0 then
    drawHeader('Empty',0,y,viewportWidth)
    y=y+27
    local r,g,b=accent()
    -- A display-only summary avoids routing drops to an arbitrary bag slot.
    if not W.emptySummary then
     local summary=CreateFrame('Frame',nil,content,'BackdropTemplate')
     summary:SetSize(SIZE,SIZE)
     summary:SetBackdrop({bgFile='Interface\\Buttons\\WHITE8X8',edgeFile='Interface\\Tooltips\\UI-Tooltip-Border',edgeSize=8})
     summary:SetBackdropColor(.08,.09,.11,.96)
     summary:SetBackdropBorderColor(r,g,b,.25)
     summary.count=text(summary,'',10)
     summary.count:SetPoint('BOTTOMRIGHT',-3,3)
     W.emptySummary=summary
    end
    W.emptySummary:SetSize(SIZE,SIZE)
    W.emptySummary.count:SetText(tostring(#empty))
    W.emptySummary:ClearAllPoints()
    W.emptySummary:SetPoint('TOPLEFT',content,'TOPLEFT',0,-y)
    W.emptySummary:Show()
    y=y+SIZE+GAP+9
   end
  end
  local activeSlots=liveSnapshot and liveSlots or cachedSlots
  local inactiveSlots=liveSnapshot and cachedSlots or liveSlots
  for i=used+1,#activeSlots do activeSlots[i]:Hide() end
  for i=1,#inactiveSlots do inactiveSlots[i]:Hide() end
 for i=headerCount+1,#headers do headers[i]:Hide() end
  return math.max(100,y+5)
 end
 ns.PanelTemplate:LayoutScrollArea(scroll,content,37,17,34,renderContent)
 local record=D:GetCharacter(key)
   if titleText then
    if accountBankMode then
     if selectedKey=='WARBAND' then
      titleText:SetText('Warband Bank')
     else
      titleText:SetText(tostring(key:match('^([^-]+)') or key).."'s Bank")
     end
    else
     local displayName=record and record.name or key:match('^([^-]+)') or key
     titleText:SetText(tostring(displayName).."'s Inventory")
    end
   end
   if currencyText then
    local money=accountBankMode and selectedKey=='WARBAND' and snapshot and snapshot.money
     or (not (accountBankMode and selectedKey=='WARBAND') and record and record.money)
    if current and type(GetMoney)=='function' then
     local ok,value=pcall(GetMoney)
     if ok and type(value)=='number' and not (issecretvalue and issecretvalue(value)) then money=value end
    end
    if type(money)=='number' and not (issecretvalue and issecretvalue(money)) then
     local value=('%dg  %ds  %dc'):format(math.floor(money/10000),math.floor((money%10000)/100),money%100)
     local recorded=accountBankMode and selectedKey=='WARBAND' and snapshot and snapshot.moneyCapturedAt
     if type(recorded)=='number' and not (issecretvalue and issecretvalue(recorded)) and type(date)=='function' then
      value=value..' | '..date('%Y-%m-%d %H:%M',recorded)
     end
     currencyText:SetText(value)
    else currencyText:SetText('Currency not recorded') end
   end
 local displayCount=#found+(mode=='category' and #newItems or 0)
 if accountBankMode then
  local timestamp=snapshot and snapshot.capturedAt
  if snapshot then
   subtitle:SetText('READ ONLY | '..displayCount..' cached items | '..
    (timestamp and type(date)=='function' and date('%Y-%m-%d %H:%M',timestamp) or 'Time unavailable'))
  else
   subtitle:SetText('READ ONLY | No bank snapshot. Visit a bank to capture one.')
  end
 elseif not snapshot then
  local freshness=liveSnapshot and 'LIVE'
   or (current and (record and 'STALE SNAPSHOT' or 'SNAPSHOT UNAVAILABLE') or 'CACHED')
  local captureFailure=current and not liveSnapshot and lastCaptureError
   and (' | Capture failed: '..tostring(lastCaptureError)) or ''
  subtitle:SetText(freshness..captureFailure..' | '..displayCount..' items | '..
   (record and date('%Y-%m-%d %H:%M',record.updated or time()) or 'Not recorded'))
 end
 if liveSnapshot and ns.Triage and ns.Triage.GetSellableJunkValue then
  local total,incomplete=ns.Triage:GetSellableJunkValue(items,getVendorPrice)
  local qos=ns.EnhancedQoL
  local summary=qos and qos.GetBagSummary and qos:GetBagSummary()
  local function format(value)
   return qos and qos.FormatCoinValue and qos:FormatCoinValue(value) or moneyText(value)
  end
  local valueText=format(total)
  if incomplete then
   valueText=total>0 and ('at least '..valueText..' (incomplete)') or 'Unknown (incomplete)'
  end
  local junkText=summary and format(summary.junkValue) or 'Unknown (incomplete)'
  if summary and summary.unknown then
   junkText=summary.junkValue>0 and ('at least '..junkText..' (incomplete)') or 'Unknown (incomplete)'
  end
  subtitle:SetText('LIVE | '..displayCount..' items | Junk Value: '..junkText..' | Safe to Sell: '..valueText)
 end
end
local chooseCharacter
local function buildBrowser()
 if browser then return end
 browser=CreateFrame('Frame','ArmoryInventoryCharacterBrowser',UIParent,'BackdropTemplate')
 browser:SetSize(330,430);browser:SetPoint('RIGHT',win,'LEFT',-14,0)
 browser:SetFrameStrata('DIALOG');browser:SetMovable(true);browser:SetClampedToScreen(true);browser:EnableMouse(true)
 browser:RegisterForDrag('LeftButton')
 browser:SetScript('OnDragStart',function(self) if not InCombatLockdown() then self:StartMoving() end end)
 browser:SetScript('OnDragStop',function(self) self:StopMovingOrSizing();C:ClampToScreen(self) end)
 browser:SetBackdrop({bgFile='Interface\\Buttons\\WHITE8X8',edgeFile='Interface\\Tooltips\\UI-Tooltip-Border',edgeSize=16})
 browser:SetBackdropColor(.045,.05,.07,.97)
 local r,g,b=accent();browser:SetBackdropBorderColor(r,g,b,1)
 local title=text(browser,'ACCOUNT INVENTORY',16);title:SetPoint('TOPLEFT',17,-17);title:SetTextColor(r,g,b)
 local close=CreateFrame('Button',nil,browser,'UIPanelCloseButton');close:SetPoint('TOPRIGHT',-3,-3)
 local inventoryButton=CreateFrame('Button',nil,browser,'UIPanelButtonTemplate')
 inventoryButton:SetSize(140,24);inventoryButton:SetPoint('TOPLEFT',18,-47);inventoryButton:SetText('Inventory')
 inventoryButton:SetScript('OnClick',function()
  accountStorage='inventory'
  if selectedKey=='WARBAND' then selectedKey=nil end
  W:Refresh()
  chooseCharacter()
 end)
 local bankButton=CreateFrame('Button',nil,browser,'UIPanelButtonTemplate')
 bankButton:SetSize(140,24);bankButton:SetPoint('LEFT',inventoryButton,'RIGHT',8,0);bankButton:SetText('Bank')
 bankButton:SetScript('OnClick',function()
  accountStorage='bank'
  if not selectedKey or selectedKey=='WARBAND' then selectedKey='WARBAND' end
  W:Refresh()
  chooseCharacter()
 end)
 browser:Hide()
 if UISpecialFrames then table.insert(UISpecialFrames,browser:GetName()) end
 if ns.LayoutManager then ns.LayoutManager:Register('InventoryCharacters',browser) end
end
local function updateBagSlots()
 if not bagPanel then return end
 local ids={'Bag1Slot','Bag2Slot','Bag3Slot','Bag4Slot','ReagentBag0Slot'}
 for i,token in ipairs(ids) do
  local b=bagButtons[i]
  local slot
  if i==5 then
   if C_Container and type(C_Container.ContainerIDToInventoryID)=='function' then
    local ok,resolved=pcall(C_Container.ContainerIDToInventoryID,5)
    if ok and type(resolved)=='number' and not (issecretvalue and issecretvalue(resolved)) then
     slot=resolved
    end
   end
   if not slot and type(INVSLOT_REAGENTBAG)=='number' and not (issecretvalue and issecretvalue(INVSLOT_REAGENTBAG)) then
    slot=INVSLOT_REAGENTBAG
   end
  else
    if C_Container and type(C_Container.ContainerIDToInventoryID)=='function' then
     local ok,resolved=pcall(C_Container.ContainerIDToInventoryID,i)
     if ok and type(resolved)=='number' and not (issecretvalue and issecretvalue(resolved)) then
      slot=resolved
     end
    end
    if not slot then
     if GetInventorySlotInfo and type(GetInventorySlotInfo)=='function' then
      local ok,resolved=pcall(GetInventorySlotInfo,token)
      if ok and type(resolved)=='number' and not (issecretvalue and issecretvalue(resolved)) then
       slot=resolved
      end
     end
    end
  end
  b.slot=slot
  local capacity=0
  if C_Container and type(C_Container.GetContainerNumSlots)=='function' then
   local ok,n=pcall(C_Container.GetContainerNumSlots,i)
   if ok and type(n)=='number' and not (issecretvalue and issecretvalue(n)) then capacity=n end
  end
  if b.capacity then b.capacity:SetText(capacity>0 and ('('..capacity..')') or '(-)') end
  if type(slot)=='number' then
   local icon=GetInventoryItemTexture and GetInventoryItemTexture('player',slot)
   b.icon:SetTexture(icon or 'Interface\\Icons\\INV_Misc_Bag_08')
   b:SetAlpha(icon and 1 or .5)
  else b.icon:SetTexture('Interface\\Icons\\INV_Misc_Bag_08');b:SetAlpha(.3) end
 end
end
local function buildBagPanel()
 if bagPanel then return end
 bagPanel=CreateFrame('Frame','ArmoryInventoryBagSlots',win,'BackdropTemplate')
 bagPanel:SetSize(285,78)
 bagPanel:SetPoint('TOP',win,'BOTTOM',0,-3)
 bagPanel:SetFrameStrata('DIALOG')
 bagPanel:EnableMouse(true)
 bagPanel:SetBackdrop({bgFile='Interface\\Buttons\\WHITE8X8',edgeFile='Interface\\Tooltips\\UI-Tooltip-Border',edgeSize=14})
 bagPanel:SetBackdropColor(.045,.05,.07,.97)
 local r,g,b=accent();bagPanel:SetBackdropBorderColor(r,g,b,1)
 for i=1,5 do
  local button=CreateFrame('Button',nil,bagPanel)
  button:SetSize(42,42);button:SetPoint('TOPLEFT',bagPanel,'TOPLEFT',12+(i-1)*53,-8)
  local icon=button:CreateTexture(nil,'ARTWORK');icon:SetAllPoints();button.icon=icon
  local label=text(button,i==5 and 'R' or tostring(i),10);label:SetPoint('TOPRIGHT',button,'BOTTOM',-2,-3);label:SetTextColor(1,.8,.1)
  local capacity=text(button,'(-)',10);capacity:SetPoint('LEFT',label,'RIGHT',3,0);capacity:SetTextColor(.72,.74,.78);button.capacity=capacity
  button:SetScript('OnEnter',function(self)
   GameTooltip:SetOwner(self,'ANCHOR_RIGHT')
   if type(self.slot)=='number' and not (issecretvalue and issecretvalue(self.slot)) and GameTooltip.SetInventoryItem then
    GameTooltip:SetInventoryItem('player',self.slot)
   else GameTooltip:AddLine('Bag slot unavailable') end
   GameTooltip:Show()
  end)
  button:SetScript('OnLeave',function()GameTooltip:Hide()end)
  button:SetScript('OnClick',function(self)
   if selectedKey and selectedKey~=D:GetKey() then return end
   if InCombatLockdown and InCombatLockdown() then return end
   if self.slot and type(PickupInventoryItem)=='function' then
    PickupInventoryItem(self.slot)
    C_Timer.After(.1,updateBagSlots)
   end
  end)
  bagButtons[i]=button
 end
 bagPanel:Hide()
end
local function toggleBagSlots()
 if selectedKey and selectedKey~=D:GetKey() then
  if bagPanel then bagPanel:Hide() end
  return
 end
 buildBagPanel()
 if bagPanel:IsShown() then bagPanel:Hide() else updateBagSlots();bagPanel:Show() end
end
chooseCharacter=function()
 buildBrowser()
 for _,b in ipairs(browserRows) do b:Hide() end
 local keys={}
 for key in pairs(D:GetCharacters()) do keys[#keys+1]=key end
 table.sort(keys)
 if accountStorage=='bank' then
  table.insert(keys,1,'WARBAND')
 else
  table.insert(keys,1,D:GetKey())
 end
 local seen={}
 local row=0
 for _,key in ipairs(keys) do
  if not seen[key] then
   seen[key]=true;row=row+1
   local button=browserRows[row]
   if not button then
    button=CreateFrame('Button',nil,browser,'UIPanelButtonTemplate')
    button:SetSize(290,26);browserRows[row]=button
   end
   button:ClearAllPoints();button:SetPoint('TOPLEFT',browser,'TOPLEFT',18,-79-(row-1)*29)
   button:SetText(key=='WARBAND' and 'Warband Bank' or key)
   button:SetScript('OnClick',function()
    if accountStorage=='bank' then
     if key=='WARBAND' then
      selectedKey='WARBAND'
     else
      selectedKey=key
     end
    else
     selectedKey=key==D:GetKey() and nil or key
    end
    W:Refresh()
   end)
   button:Show()
  end
 end
 browser:Show()
 C:ClampToScreen(browser)
end
function W:Build()
 if win then return end
 win=CreateFrame('Frame','ArmoryInventoryWindow',UIParent,'BackdropTemplate')
 local settings=db()
 local layout=C:GetLayoutSettings()
 win:SetSize(layout.windowWidth,layout.windowHeight);win:SetPoint('CENTER',UIParent,'CENTER',230,0)
 win:SetFrameStrata('DIALOG');win:SetMovable(true);win:SetClampedToScreen(true);win:EnableMouse(true)
 win:RegisterForDrag('LeftButton');win:SetScript('OnDragStart',function(self)if not InCombatLockdown() then self:StartMoving() end end)
 win:SetScript('OnDragStop',function(self)
  self:StopMovingOrSizing()
  C:ClampToScreen(self)
  local saved,message=C:CaptureWindowPosition('inventory',self)
  if not saved and message and message~=W.lastPositionMessage then
   W.lastPositionMessage=message
   print('Armory: Window position is kept for this session only. '..tostring(message))
  end
 end)
 win:SetResizable(true)
 C:TrackWindowResizeBounds(win,function()
  if W.LayoutToolbar then W:LayoutToolbar() end
  if scroll and content and win:IsShown() then W:Refresh(true) end
  syncSettingsDimensions(win:GetWidth(),win:GetHeight())
 end)
 local resize=CreateFrame('Button',nil,win)
 resize:SetSize(19,19);resize:SetPoint('BOTTOMRIGHT',win,'BOTTOMRIGHT',-3,3)
 resize:SetFrameLevel(win:GetFrameLevel()+10)
 local grip=resize:CreateTexture(nil,'OVERLAY')
 grip:SetAllPoints();grip:SetTexture('Interface\\ChatFrame\\UI-ChatIM-SizeGrabber-Up')
 local function startResize(self,button,point)
  if button~='LeftButton' or (InCombatLockdown and InCombatLockdown()) then return end
  self.resizing=true
  self.elapsed=0
  self.sizePoint=point
  self.lastNarrow=win:GetWidth()<390
  self.lastLayoutWidth=scroll:GetWidth()
  self.lastLayoutHeight=scroll:GetHeight()
  self.lastSizeWidth=win:GetWidth()
  self.lastSizeHeight=win:GetHeight()
  self.startSizeWidth=math.floor(win:GetWidth()+.5)
  self.startSizeHeight=math.floor(win:GetHeight()+.5)
  win:StartSizing(point)
 end
 local function updateResize(self,elapsed)
  if not self.resizing then return end
  self.elapsed=(self.elapsed or 0)+elapsed
  if self.elapsed<.10 then return end
  self.elapsed=0
  local narrow=win:GetWidth()<390
  if self.lastNarrow~=narrow then
   self.lastNarrow=narrow
   W:LayoutToolbar()
  end
  local width,height=scroll:GetWidth(),scroll:GetHeight()
  if math.abs(width-(self.lastLayoutWidth or width))>=1
   or math.abs(height-(self.lastLayoutHeight or height))>=1 then
   self.lastLayoutWidth,self.lastLayoutHeight=width,height
   W:Refresh(true)
  end
  local currentWidth,currentHeight=win:GetWidth(),win:GetHeight()
  if math.abs(currentWidth-(self.lastSizeWidth or currentWidth))>=1
   or math.abs(currentHeight-(self.lastSizeHeight or currentHeight))>=1 then
   self.lastSizeWidth=currentWidth
   self.lastSizeHeight=currentHeight
   syncSettingsDimensions(currentWidth,currentHeight)
  end
 end
 local function finishResize(self)
  if not self.resizing then return end
  self.resizing=false
  self.lastLayoutWidth=nil
  self.lastLayoutHeight=nil
  self.lastSizeWidth=nil
  self.lastSizeHeight=nil
  win:StopMovingOrSizing()
  C:ClampToScreen(win)
  local layout=C:GetLayoutSettings()
  local width,height=math.floor(win:GetWidth()+.5),math.floor(win:GetHeight()+.5)
  local startWidth,startHeight=self.startSizeWidth,self.startSizeHeight
  self.startSizeWidth=nil
  self.startSizeHeight=nil
  local minWidth,minHeight,maxWidth,maxHeight=C:GetWindowResizeBounds(win)
  if layout.snapToGrid then
   local cell=SIZE+GAP
   local maxGridWidth=minWidth+math.floor((maxWidth-minWidth)/cell)*cell
   local maxGridHeight=minHeight+math.floor((maxHeight-minHeight)/cell)*cell
   if self.sizePoint~='BOTTOM' then
    width=minWidth+math.floor((width-minWidth)/cell+.5)*cell
    width=math.min(width,maxGridWidth)
   end
   if self.sizePoint~='RIGHT' then
    height=minHeight+math.floor((height-minHeight)/cell+.5)*cell
    height=math.min(height,maxGridHeight)
   end
  end
  self.sizePoint=nil
  width=math.floor(math.max(minWidth,math.min(maxWidth,width))+.5)
  height=math.floor(math.max(minHeight,math.min(maxHeight,height))+.5)
  win:SetSize(width,height)
  local saveError
  if width~=startWidth then
   local saved,message=C:SetLayoutOption('windowWidth',width)
   if not saved then saveError=message end
  end
  if height~=startHeight then
   local saved,message=C:SetLayoutOption('windowHeight',height)
   if not saved and not saveError then saveError=message end
  end
  if saveError then
   print('Armory: '..tostring(saveError))
  end
  W:LayoutToolbar()
  W:Refresh(true)
  syncSettingsDimensions(width,height)
 end
 resize:SetScript('OnMouseDown',function(self,button)startResize(self,button,'BOTTOMRIGHT')end)
 resize:SetScript('OnUpdate',updateResize)
 resize:SetScript('OnMouseUp',finishResize)
 local rightResize=CreateFrame('Button',nil,win)
 rightResize:SetWidth(8)
 rightResize:SetPoint('TOPRIGHT',win,'TOPRIGHT',-2,-30)
 rightResize:SetPoint('BOTTOMRIGHT',win,'BOTTOMRIGHT',-2,22)
 rightResize:SetFrameLevel(win:GetFrameLevel()+10)
 rightResize:SetScript('OnMouseDown',function(self,button)startResize(self,button,'RIGHT')end)
 rightResize:SetScript('OnUpdate',updateResize)
 rightResize:SetScript('OnMouseUp',finishResize)
 local bottomResize=CreateFrame('Button',nil,win)
 bottomResize:SetHeight(8)
 bottomResize:SetPoint('BOTTOMLEFT',win,'BOTTOMLEFT',20,2)
 bottomResize:SetPoint('BOTTOMRIGHT',win,'BOTTOMRIGHT',-22,2)
 bottomResize:SetFrameLevel(win:GetFrameLevel()+10)
 bottomResize:SetScript('OnMouseDown',function(self,button)startResize(self,button,'BOTTOM')end)
 bottomResize:SetScript('OnUpdate',updateResize)
 bottomResize:SetScript('OnMouseUp',finishResize)
 win:SetBackdrop({bgFile='Interface\\Buttons\\WHITE8X8',edgeFile='Interface\\Tooltips\\UI-Tooltip-Border',edgeSize=18,insets={left=6,right=6,top=6,bottom=6}})
 win:SetBackdropColor(.045,.05,.07,.96)
 local r,g,b=accent();win:SetBackdropBorderColor(r,g,b,1)
 titleText=text(win,'Inventory',17);local title=titleText;title:SetPoint('TOPLEFT',20,-17);title:SetTextColor(r,g,b)
 subtitle=text(win,'',10);subtitle:SetPoint('TOPLEFT',20,-43)
 currencyText=text(win,'',12);currencyText:SetPoint('BOTTOMRIGHT',-23,13)
 local close=CreateFrame('Button',nil,win,'UIPanelCloseButton');close:SetPoint('TOPRIGHT',-4,-4)
 modeButton=nil
 local modeButtons={}
 local modeData={
  {key='category',text='Categories',icon='Interface\\Icons\\INV_Misc_Bag_09'},
  {key='unified',text='All Items',icon='Interface\\Icons\\INV_Misc_Bag_10'},
  {key='triage',text='Obsidian Triage',icon='Interface\\Icons\\INV_Misc_Coin_01'}
 }
 local function updateModeButtons()
  for _,entry in ipairs(modeButtons) do
   entry.selected=entry.mode==mode
   entry:SetAlpha(entry.selected and 1 or .55)
   if entry.border then
    local r,g,b=accent()
    entry.border:SetBackdropBorderColor(entry.selected and r or .25,entry.selected and g or .25,entry.selected and b or .25,entry.selected and 1 or .45)
   end
  end
 end
 function W:SyncViewMode()
  mode=C:GetViewMode()
  updateModeButtons()
  if triageManagerButton then triageManagerButton:SetShown(mode=='triage') end
  if cleanupButton then cleanupButton:SetShown(mode=='unified') end
 end
 for index,entry in ipairs(modeData) do
  local button=CreateFrame('Button',nil,win)
  button:SetSize(28,28);button:SetPoint('TOPLEFT',17+(index-1)*34,-64)
  button.mode=entry.key
  local border=CreateFrame('Frame',nil,button,'BackdropTemplate');border:SetAllPoints()
  border:SetBackdrop({edgeFile='Interface\\Tooltips\\UI-Tooltip-Border',edgeSize=8})
  button.border=border
  local icon=button:CreateTexture(nil,'ARTWORK');icon:SetAllPoints();icon:SetTexture(entry.icon)
  button:SetScript('OnEnter',function(self)
   GameTooltip:SetOwner(self,'ANCHOR_RIGHT');GameTooltip:SetText(entry.text);GameTooltip:Show()
  end)
  button:SetScript('OnLeave',function()GameTooltip:Hide()end)
  button:SetScript('OnClick',function()
   local saved,message=C:SetViewMode(entry.key)
   if not saved and message then print('Armory: View choice is for this session only. '..message) end
   mode=entry.key
   if triageManagerButton then triageManagerButton:SetShown(mode=='triage') end
   if cleanupButton then
    if mode=='unified' then cleanupButton:Show() else cleanupButton:Hide() end
   end
   updateModeButtons();W:Refresh()
  end)
  modeButtons[index]=button
 end
 characterButton=CreateFrame('Button',nil,win,'UIPanelButtonTemplate');characterButton:SetSize(120,24)
 characterButton:SetPoint('LEFT',modeButtons[3],'RIGHT',8,0);characterButton:SetText('View Account')
 characterButton:SetScript('OnClick',chooseCharacter)
 search=CreateFrame('EditBox',nil,win,'InputBoxTemplate');search:SetSize(88,24)
 search:SetPoint('LEFT',characterButton,'RIGHT',13,0);search:SetAutoFocus(false)
 local clearSearch=CreateFrame('Button',nil,search)
 clearSearch:SetSize(16,16)
 clearSearch:SetPoint('RIGHT',search,'RIGHT',-3,0)
 clearSearch:SetFrameLevel(search:GetFrameLevel()+2)
 local clearLabel=clearSearch:CreateFontString(nil,'OVERLAY','GameFontNormalSmall')
 clearLabel:SetPoint('CENTER');clearLabel:SetText('X');clearLabel:SetTextColor(.95,.65,.35)
 clearSearch:SetScript('OnClick',function()search:SetText('');search:ClearFocus()end)
 clearSearch:Hide()
 search:SetTextInsets(3,20,0,0)
 search:SetScript('OnEnter',function(self) if C.ShowSearchHelp then C:ShowSearchHelp(self) end end)
 search:SetScript('OnLeave',function() if GameTooltip then GameTooltip:Hide() end end)
 local searchUpdateSerial=0
 search:SetScript('OnTextChanged',function(self)
  local value=self:GetText() or ''
  filter=string.lower(value)
  if value~='' then clearSearch:Show() else clearSearch:Hide() end
  searchUpdateSerial=searchUpdateSerial+1
  local serial=searchUpdateSerial
  local function update() if serial==searchUpdateSerial then W:Refresh(false,false) end end
  if C_Timer and type(C_Timer.After)=='function' then C_Timer.After(.15,update) else update() end
 end)
 search:SetScript('OnEscapePressed',function(self)self:ClearFocus()end)
 local bagButton=CreateFrame('Button',nil,win)
 bagButton:SetSize(22,22);bagButton:SetPoint('BOTTOMLEFT',win,'BOTTOMLEFT',17,10)
 local bagIcon=bagButton:CreateTexture(nil,'ARTWORK');bagIcon:SetAllPoints()
 bagIcon:SetTexture('Interface\\Icons\\INV_Misc_Bag_08')
 bagButton:SetScript('OnClick',toggleBagSlots)
 bagButton:SetScript('OnEnter',function(self) GameTooltip:SetOwner(self,'ANCHOR_RIGHT');GameTooltip:AddLine('Equipped Bag Slots');GameTooltip:Show() end)
 bagButton:SetScript('OnLeave',function()GameTooltip:Hide()end)
 gearButton=CreateFrame('Button',nil,win)
 gearButton:SetSize(20,20);gearButton:SetPoint('LEFT',bagButton,'RIGHT',7,0)
 local gearIcon=gearButton:CreateTexture(nil,'ARTWORK')
 gearIcon:SetAllPoints()
 gearIcon:SetTexture('Interface\\Buttons\\UI-OptionsButton')
 gearIcon:SetVertexColor(.78,.65,.38)
 gearButton:SetScript('OnEnter',function(self)
  gearIcon:SetVertexColor(1,.83,.42)
  GameTooltip:SetOwner(self,'ANCHOR_RIGHT')
  GameTooltip:AddLine('Inventory Settings')
  GameTooltip:Show()
 end)
 gearButton:SetScript('OnLeave',function()
  gearIcon:SetVertexColor(.78,.65,.38)
  GameTooltip:Hide()
 end)
 gearButton:SetScript('OnClick',function()
  if not ns.OpenSettingsPage then
   print('Armory: Inventory Settings page is unavailable.')
   return
  end
  if not ns.OpenSettingsPage('Bags','Inventory') then
   print('Armory: Could not open Inventory Settings.')
  end
 end)
 local triageManager=CreateFrame('Button',nil,win)
 triageManagerButton=triageManager
 triageManager:SetSize(20,20);triageManager:SetPoint('LEFT',gearButton,'RIGHT',7,0)
 local triageIcon=triageManager:CreateTexture(nil,'ARTWORK');triageIcon:SetAllPoints()
 triageIcon:SetTexture('Interface\\Icons\\INV_Misc_Coin_01')
 triageManager:SetScript('OnEnter',function()
  GameTooltip:SetOwner(triageManager,'ANCHOR_RIGHT')
  GameTooltip:SetText('Triage Item Controls')
  GameTooltip:AddLine(selectedTriageItem and 'Manage hovered item' or 'Hover an item, then choose this control',.75,.75,.75)
  GameTooltip:Show()
 end)
 triageManager:SetScript('OnLeave',function()GameTooltip:Hide()end)
 triageManager:SetScript('OnClick',function()
  if not selectedTriageItem or not ns.Triage then
   print('Armory: Hover an item in Triage mode before opening item controls.')
   return
  end
  if not MenuUtil or not MenuUtil.CreateContextMenu then return end
  MenuUtil.CreateContextMenu(triageManager,function(_,root)
   root:CreateTitle('Obsidian Triage')
   for _,category in ipairs(ns.Triage.categories) do
    root:CreateButton(category,function()
     if ns.Triage:SetManual(selectedTriageItem,category)==false then
      print('Armory: That manual classification is not eligible for this item.')
     end
     W:Refresh()
    end)
   end
   root:CreateDivider()
   local protected=ns.Triage:IsProtected(selectedTriageItem)
   root:CreateButton(protected and 'Remove Protection' or 'Protect Item',function()
    ns.Triage:SetProtected(selectedTriageItem,not protected)
    W:Refresh()
   end)
   root:CreateButton('Reset to Automatic',function()
    ns.Triage:SetManual(selectedTriageItem,nil)
    W:Refresh()
   end)
   root:CreateDivider()
   local note=ns.Triage:GetNote(selectedTriageItem)
   root:CreateButton(note and 'Edit Personal Note' or 'Add Personal Note',function()
    ns.Triage:EditNote(selectedTriageItem)
   end)
   if note then
    root:CreateButton('Remove Personal Note',function()
     ns.Triage:SetNote(selectedTriageItem,nil)
     W:Refresh()
    end)
   end
   local reservation=ns.Triage:GetCraftingReservation(selectedTriageItem)
   root:CreateDivider()
   root:CreateButton(reservation and ('Clear Crafting Reservation ('..reservation..')') or 'Reserve 1 for Crafting',function()
    if reservation then ns.Triage:SetCraftingReservation(selectedTriageItem,nil)
    else ns.Triage:SetCraftingReservation(selectedTriageItem,1) end
    W:Refresh()
   end)
  end)
 end)
 triageManager:Hide()
 local function updateTriageToolbar()
  triageManager:SetShown(mode=='triage')
 end
 cleanupButton=CreateFrame('Button',nil,win)
 cleanupButton:SetSize(22,22);cleanupButton:SetPoint('LEFT',triageManagerButton,'RIGHT',7,0)
 local cleanupIcon=cleanupButton:CreateTexture(nil,'ARTWORK');cleanupIcon:SetAllPoints()
 cleanupIcon:SetTexture('Interface\\Buttons\\UI-RefreshButton')
 cleanupButton:SetScript('OnClick',function()
  if selectedKey and selectedKey~=D:GetKey() then
   print('Armory: Cleanup is available only for the current character.')
   return
  end
  if InCombatLockdown and InCombatLockdown() then
   print('Armory: Cleanup cannot run during combat.')
   return
  end
  if not C_Container or type(C_Container.SortBags)~='function' then
   print('Armory: Blizzard bag sorting is unavailable.')
   return
  end
  local ok,err=pcall(C_Container.SortBags)
  if not ok then
   print('Armory: Cleanup failed: '..tostring(err))
   return
  end
  if C_Timer and type(C_Timer.After)=='function' then
   C_Timer.After(.5,function() if win and win:IsShown() then W:Refresh() end end)
  else W:Refresh() end
 end)
 cleanupButton:SetScript('OnEnter',function(self)
  GameTooltip:SetOwner(self,'ANCHOR_RIGHT');GameTooltip:AddLine('Cleanup Bags');GameTooltip:Show()
 end)
 cleanupButton:SetScript('OnLeave',function()GameTooltip:Hide()end)
 cleanupButton:Hide()
 scroll=CreateFrame('ScrollFrame',nil,win,'UIPanelScrollFrameTemplate')
 scroll:SetPoint('TOPLEFT',17,-105);scroll:SetPoint('BOTTOMRIGHT',-34,37)
 function W:LayoutToolbar()
  if not search or not scroll then return end
  search:ClearAllPoints()
  scroll:ClearAllPoints()
  if win:GetWidth()<390 then
   search:SetWidth(88)
   search:SetPoint('TOPLEFT',win,'TOPLEFT',23,-101)
   scroll:SetPoint('TOPLEFT',17,-145)
  else
   search:SetWidth(88)
   search:SetPoint('LEFT',characterButton,'RIGHT',13,0)
   scroll:SetPoint('TOPLEFT',17,-105)
  end
  scroll:SetPoint('BOTTOMRIGHT',scroll.ScrollBar:IsShown() and -34 or -17,37)
 end
 W:LayoutToolbar()
 content=CreateFrame('Frame',nil,scroll);content:SetSize(445,200);scroll:SetScrollChild(content)
 win:SetScript('OnShow',function()W:Refresh()end)
 win:SetScript('OnHide',function()
  selectedKey=nil
  accountStorage='inventory'
  if browser then browser:Hide() end
  if bagPanel then bagPanel:Hide() end
 end)
 win:Hide()
 if ns.LayoutManager then ns.LayoutManager:Register('Inventory',win) end
 C:ApplyWindowPosition('inventory',win)
 C:ClampToScreen(win)
 if UISpecialFrames then table.insert(UISpecialFrames,win:GetName()) end
 W:SyncViewMode()
end
function W:ApplyLayoutSettings()
 local layout=C:GetLayoutSettings()
 if not win then
  SIZE,GAP=layout.itemSize,layout.itemPadding
  syncSettingsDimensions(layout.windowWidth,layout.windowHeight)
  return
 end
 if InCombatLockdown and InCombatLockdown() then
  layoutApplyPending=true
  syncSettingsDimensions(layout.windowWidth,layout.windowHeight)
  return
 end
 layoutApplyPending=false
 if self.SyncViewMode then self:SyncViewMode() end
 SIZE,GAP=layout.itemSize,layout.itemPadding
 C:RefreshWindowResizeBounds(win)
 local minWidth,minHeight,maxWidth,maxHeight=C:GetWindowResizeBounds(win)
 win:SetSize(math.max(minWidth,math.min(maxWidth,layout.windowWidth)),
  math.max(minHeight,math.min(maxHeight,layout.windowHeight)))
 if self.LayoutToolbar then self:LayoutToolbar() end
 C:ApplyWindowPosition('inventory',win)
 C:ClampToScreen(win)
 if win:IsShown() then self:Refresh(true) end
 syncSettingsDimensions(win:GetWidth(),win:GetHeight())
end
-- Profile changes re-apply every storage window (inventory, character bank, warband bank).
local applyInventoryLayout=W.ApplyLayoutSettings
function W:ApplyLayoutSettings()
 applyInventoryLayout(self)
 if ns.BankWindow and ns.BankWindow.ApplyLayoutSettings then ns.BankWindow:ApplyLayoutSettings() end
end
function W:IsOpen()
 return win~=nil and win:IsShown()
end
function W:Open()
 self:Build()
 if not win:IsShown() then win:Show() end
end
function W:Close()
 self.openedByInteraction=nil
 if not win then return end
 if win:IsShown() then win:Hide() end
 if browser then browser:Hide() end
 if bagPanel then bagPanel:Hide() end
end
function W:Toggle()
 self.openedByInteraction=nil
 self:Build()
 if win:IsShown() then
  win:Hide()
  if browser then browser:Hide() end
  if bagPanel then bagPanel:Hide() end
 else win:Show() end
end
SLASH_ARMORYINVENTORY1='/armoryinventory'
SlashCmdList.ARMORYINVENTORY=function()W:Toggle()end
local pendingVendorRefresh={}
local vendorRefreshScheduled=false
local searchMetadataRefreshScheduled=false
local function refreshVendorData()
 vendorRefreshScheduled=false
 if win and win:IsShown() then W:Refresh(false,true) end
 for id in pairs(pendingVendorRefresh) do
  pendingVendorRefresh[id]=nil
  refreshTriageTooltip(id)
 end
end
local events=CreateFrame('Frame');events:RegisterEvent('PLAYER_ENTERING_WORLD');events:RegisterEvent('BAG_UPDATE_DELAYED');events:RegisterEvent('PLAYER_EQUIPMENT_CHANGED');events:RegisterEvent('PLAYER_REGEN_ENABLED');events:RegisterEvent('ITEM_PUSH');events:RegisterEvent('BANKFRAME_OPENED');events:RegisterEvent('BANKFRAME_CLOSED');events:RegisterEvent('GET_ITEM_INFO_RECEIVED');events:RegisterEvent('ITEM_DATA_LOAD_RESULT')
events:SetScript('OnEvent',function(_,event,itemID,success)
 if event=='GET_ITEM_INFO_RECEIVED' or event=='ITEM_DATA_LOAD_RESULT' then
  local layout=C:GetLayoutSettings()
  local needsMetadata=filter~='' or (mode=='unified' and layout.allItemsGrouping~='None')
   or layout.indicatorItemLevel or layout.indicatorBoe or layout.indicatorBoa
   or layout.indicatorWarbound or layout.indicatorQuest or layout.indicatorJunk
  if needsMetadata and win and win:IsShown() and not searchMetadataRefreshScheduled then
   searchMetadataRefreshScheduled=true
   local function refreshSearch()
    searchMetadataRefreshScheduled=false
    W:Refresh(false,false)
   end
   if C_Timer and type(C_Timer.After)=='function' then C_Timer.After(.15,refreshSearch) else refreshSearch() end
  end
  if type(itemID)=='number' and vendorInfoPending[itemID] then
   vendorInfoPending[itemID]=success==true and 'loaded' or 'failed'
   pendingVendorRefresh[itemID]=true
   if not vendorRefreshScheduled then
    vendorRefreshScheduled=true
    if C_Timer and type(C_Timer.After)=='function' then
     C_Timer.After(0,refreshVendorData)
    else
     refreshVendorData()
    end
   end
  end
  return
 end
 if event=='PLAYER_REGEN_ENABLED' and layoutApplyPending then W:ApplyLayoutSettings() end
 if win and win:IsShown() then W:Refresh() end
 if bagPanel and bagPanel:IsShown() then updateBagSlots() end
end)

-- Post-hooks close native bags through Blizzard's CloseAllBags while the Bags module is enabled.
local handlingBagToggle=false
local function bagsEnabled()
 return ns.ModuleManager and ns.ModuleManager.IsEnabled and ns.ModuleManager:IsEnabled('Bags')
end
local function replacementActive()
 if not bagsEnabled() then return false end
 if InCombatLockdown and InCombatLockdown() then return false end
 return true
end
local function armoryBankOwnsBags()
 return ns.BankWindow and ns.BankWindow.ShouldSuppressNativeBags
  and ns.BankWindow:ShouldSuppressNativeBags()
end
local function closeNativeBags()
 if type(CloseAllBags)~='function' then return end
 handlingBagToggle=true
 local ok,err=pcall(CloseAllBags)
 handlingBagToggle=false
 if not ok then print('Armory: Could not close Blizzard bags: '..tostring(err)) end
end
local function nativeBagToggle()
 if handlingBagToggle then return end
 if not replacementActive() then return end
 handlingBagToggle=true
 W:Toggle()
 handlingBagToggle=false
 closeNativeBags()
end
-- Bank, vendor and other interactions open bags through OpenAllBags, not the toggles.
local function nativeOpenAllBags(frame)
 if handlingBagToggle then return end
 if armoryBankOwnsBags() then closeNativeBags();return end
 if not replacementActive() then return end
 if not W:IsOpen() then
  W:Open()
  W.openedByInteraction=type(frame)=='table' and frame.GetName and frame:GetName() or true
 end
 local function closeNatives()
  if replacementActive() then closeNativeBags() end
 end
 if C_Timer and C_Timer.After then C_Timer.After(0,closeNatives) else closeNatives() end
end
local function nativeCloseAllBags(frame)
 if handlingBagToggle or not W.openedByInteraction then return end
 if frame~=nil and W.openedByInteraction~=(type(frame)=='table' and frame.GetName and frame:GetName()) then return end
 if InCombatLockdown and InCombatLockdown() then return end
 W.openedByInteraction=nil
 W:Close()
end
local bankInteractionOpen,bankOpenPending,bankClosePending=false,false,false
local function openBankInventory()
 if not bankInteractionOpen then return end
 if InCombatLockdown and InCombatLockdown() then bankOpenPending=true;return end
 bankOpenPending=false
 if not bagsEnabled() then return end
 if not W:IsOpen() then
  W:Open()
  W.openedByInteraction='BANKFRAME'
 end
 closeNativeBags()
end
local bankBagEvents=CreateFrame('Frame')
bankBagEvents:RegisterEvent('BANKFRAME_OPENED')
bankBagEvents:RegisterEvent('BANKFRAME_CLOSED')
bankBagEvents:RegisterEvent('PLAYER_REGEN_ENABLED')
bankBagEvents:SetScript('OnEvent',function(_,event)
 if event=='BANKFRAME_OPENED' then
  bankInteractionOpen=true
  bankClosePending=false
  if C_Timer and C_Timer.After then C_Timer.After(0,openBankInventory) else openBankInventory() end
 elseif event=='BANKFRAME_CLOSED' then
  bankInteractionOpen=false
  bankOpenPending=false
  if W.openedByInteraction=='BANKFRAME' then
   if InCombatLockdown and InCombatLockdown() then bankClosePending=true
   else W:Close() end
  end
 elseif event=='PLAYER_REGEN_ENABLED' then
  if bankClosePending then
   bankClosePending=false
   if W.openedByInteraction=='BANKFRAME' then W:Close() end
  end
  if bankOpenPending then openBankInventory() end
 end
end)
-- The user's own keys for Blizzard's bag actions (B = OPENALLBAGS by default) are routed
-- to an Armory button with override bindings, so B works even if another addon changes how
-- Blizzard's bag functions are reached. Overrides are cleared when replacement is off.
local bindOwner=CreateFrame('Frame')
local bindButton=CreateFrame('Button','ArmoryInventoryBindButton',UIParent)
bindButton:RegisterForClicks('AnyUp')
bindButton:SetScript('OnClick',function()
 if handlingBagToggle or not replacementActive() then return end
 handlingBagToggle=true
 W:Toggle()
 handlingBagToggle=false
 closeNativeBags()
end)
local bindingsPending=false
function W:SyncBindings()
 if InCombatLockdown and InCombatLockdown() then bindingsPending=true return end
 bindingsPending=false
 ClearOverrideBindings(bindOwner)
 if not bagsEnabled() then return end
 for _,action in ipairs({'OPENALLBAGS','TOGGLEBACKPACK'}) do
  local keys={GetBindingKey(action)}
  for _,key in ipairs(keys) do
   if key then SetOverrideBindingClick(bindOwner,true,key,'ArmoryInventoryBindButton','LeftButton') end
  end
 end
end
local bindEvents=CreateFrame('Frame')
bindEvents:RegisterEvent('PLAYER_LOGIN')
bindEvents:RegisterEvent('UPDATE_BINDINGS')
bindEvents:RegisterEvent('PLAYER_REGEN_ENABLED')
bindEvents:SetScript('OnEvent',function(_,event)
 if event=='PLAYER_REGEN_ENABLED' and not bindingsPending then return end
 W:SyncBindings()
end)
if type(ToggleAllBags)=='function' then hooksecurefunc('ToggleAllBags',nativeBagToggle) end
if type(ToggleBackpack)=='function' then hooksecurefunc('ToggleBackpack',nativeBagToggle) end
if type(ToggleBag)=='function' then hooksecurefunc('ToggleBag',nativeBagToggle) end
if type(OpenAllBags)=='function' then hooksecurefunc('OpenAllBags',nativeOpenAllBags) end
if type(CloseAllBags)=='function' then hooksecurefunc('CloseAllBags',nativeCloseAllBags) end
