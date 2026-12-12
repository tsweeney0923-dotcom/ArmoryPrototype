-- Armory Inventory Window: independent unified, categorized, and offline browsing.
local _,ns=...
local D,C=ns.InventoryData,ns.InventoryCategories
ns.InventoryWindow=ns.InventoryWindow or {}
local W=ns.InventoryWindow
local win,scroll,content,search,characterButton,modeButton,subtitle,currencyText,titleText
local liveSlots,cachedSlots,headers={},{},{}
local liveBagParents={}
local browser, browserRows=nil,{}
local bagPanel, bagButtons=nil,{}
local selectedKey,mode,filter=nil,'category',''
local SIZE,GAP,COLS=36,4,11
local function db()
 ArmoryPrototypeDB=ArmoryPrototypeDB or {}
 ArmoryPrototypeDB.inventoryUI=ArmoryPrototypeDB.inventoryUI or {mode='category',scale=1}
 return ArmoryPrototypeDB.inventoryUI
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
  icon=b:CreateTexture(nil,'ARTWORK');icon:SetPoint('TOPLEFT',2,-2);icon:SetPoint('BOTTOMRIGHT',-2,2)
 end
 local armoryCountText=text(b,'',10);armoryCountText:SetPoint('BOTTOMRIGHT',-2,2)
 local border=CreateFrame('Frame',nil,b,'BackdropTemplate');border:SetAllPoints()
 border:SetBackdrop({edgeFile='Interface\\Tooltips\\UI-Tooltip-Border',edgeSize=9})
 b.icon=icon;b.armoryCountText=armoryCountText;b.border=border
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
 local f=CreateFrame('Frame',nil,content);f:SetSize(445,24)
 local label=text(f,'',13);label:SetPoint('LEFT',4,0)
 local r,g,b=accent();label:SetTextColor(r,g,b)
 local line=f:CreateTexture(nil,'BACKGROUND');line:SetPoint('BOTTOMLEFT');line:SetPoint('BOTTOMRIGHT');line:SetHeight(1);line:SetColorTexture(r,g,b,.45)
 f.label=label;headers[i]=f;return f
end
function W:Refresh()
 if not win or not win:IsShown() then return end
 if InCombatLockdown and InCombatLockdown() then return end
 local key=selectedKey or D:GetKey()
 local current=key==D:GetKey()
 if current then D:Capture() end
 local items=D:GetItems(key)
 local found={}
 for _,item in ipairs(items) do
  local name=string.lower(item.name or '')
  if filter=='' or name:find(filter,1,true) then found[#found+1]=item end
 end
 local groups={}
 if mode=='category' then groups=C:Group(found) else groups={Unified=found} end
 local order=mode=='category' and C.order or {'Unified'}
 local y,used,headerCount=0,0,0
  local function drawHeader(label, indent)
   headerCount=headerCount+1
   local h=getHeader(headerCount);h:ClearAllPoints()
   h:SetPoint('TOPLEFT',content,'TOPLEFT',indent or 0,-y)
   h.label:SetText(label);h:Show();y=y+27
  end
  local function drawItems(list)
   for i,item in ipairs(list) do
    used=used+1
    local pool=current and liveSlots or cachedSlots
    local b=pool[used]
    if not b then b=makeSlot(current,item);pool[used]=b end
    if current then
     local parent=getLiveBagParent(item.bag)
     if b:GetParent()~=parent then b:SetParent(parent) end
     parent:SetID(item.bag)
     b:SetID(item.slot)
    end
    b.item=item;b.icon:SetTexture(item.icon or 134400)
    local n=item.count
    b.armoryCountText:SetText(type(n)=='number' and n>1 and tostring(n) or '')
    if current and type(SetItemButtonCount)=='function' then
     SetItemButtonCount(b,type(n)=='number' and n>1 and n or nil)
     if b.Count then b.Count:Hide() end
    end
    local colors=ITEM_QUALITY_COLORS
    local q=type(item.quality)=='number' and item.quality or 1
    local color=colors and colors[q]
    if color then b.border:SetBackdropBorderColor(color.r,color.g,color.b,.9)
    else b.border:SetBackdropBorderColor(.55,.43,.24,.9) end
    b:ClearAllPoints()
    b:SetPoint('TOPLEFT',content,'TOPLEFT',((i-1)%COLS)*(SIZE+GAP),-y-math.floor((i-1)/COLS)*(SIZE+GAP))
    b:Show()
   end
   y=y+math.ceil(#list/COLS)*(SIZE+GAP)+9
  end
  for _,name in ipairs(order) do
   local list=groups[name]
   if list and #list>0 then
    if mode=='category' then drawHeader(name..'  ('..#list..')') end
    local grouping=mode=='category' and C:GetGroupBy(name) or 'None'
    if grouping=='None' then drawItems(list)
    else
     local subgroups,keys={},{}
     for _,item in ipairs(list) do
      local group=C:GroupKey(item,name) or 'Unknown'
      if not subgroups[group] then subgroups[group]={};keys[#keys+1]=group end
      subgroups[group][#subgroups[group]+1]=item
     end
     table.sort(keys)
     for _,group in ipairs(keys) do
      drawHeader('  '..group..'  ('..#subgroups[group]..')',8)
      drawItems(subgroups[group])
     end
    end
   end
  end
  if current then
   local empty=getEmptyBagSlots()
   if #empty>0 then
    drawHeader('EMPTY BAG SLOTS  ('..#empty..')')
    local r,g,b=accent()
    for i,slot in ipairs(empty) do
     used=used+1
     local button=liveSlots[used]
     if not button then button=makeSlot(true,slot);liveSlots[used]=button end
     local parent=getLiveBagParent(slot.bag)
     if button:GetParent()~=parent then button:SetParent(parent) end
     parent:SetID(slot.bag)
     button:SetID(slot.slot)
     button.item=slot
     button.icon:SetTexture(nil)
     button.armoryCountText:SetText('')
     if type(SetItemButtonCount)=='function' then
      SetItemButtonCount(button,nil)
      if button.Count then button.Count:Hide() end
     end
     button.border:SetBackdropBorderColor(r,g,b,.25)
     button:ClearAllPoints()
     button:SetPoint('TOPLEFT',content,'TOPLEFT',((i-1)%COLS)*(SIZE+GAP),-y-math.floor((i-1)/COLS)*(SIZE+GAP))
     button:Show()
    end
    y=y+math.ceil(#empty/COLS)*(SIZE+GAP)+9
   end
  end
  local activeSlots=current and liveSlots or cachedSlots
  local inactiveSlots=current and cachedSlots or liveSlots
  for i=used+1,#activeSlots do activeSlots[i]:Hide() end
  for i=1,#inactiveSlots do inactiveSlots[i]:Hide() end
 for i=headerCount+1,#headers do headers[i]:Hide() end
 content:SetHeight(math.max(100,y+5))
 local record=D:GetCharacter(key)
   if titleText then
    local displayName=record and record.name or key:match('^([^-]+)') or key
    titleText:SetText('ARMORY  |  '..tostring(displayName).."'s Inventory")
   end
   if currencyText then
    local money=record and record.money
    if current and type(GetMoney)=='function' then
     local ok,value=pcall(GetMoney)
     if ok and type(value)=='number' and not (issecretvalue and issecretvalue(value)) then money=value end
    end
    if type(money)=='number' then
     currencyText:SetText(('%dg  %ds  %dc'):format(math.floor(money/10000),math.floor((money%10000)/100),money%100))
    else currencyText:SetText('Currency not yet recorded') end
   end
 subtitle:SetText((current and 'LIVE' or 'CACHED')..' | '..#found..' items | '..(record and date('%Y-%m-%d %H:%M',record.updated or time()) or 'Not recorded'))
end
local function buildBrowser()
 if browser then return end
 browser=CreateFrame('Frame','ArmoryInventoryCharacterBrowser',UIParent,'BackdropTemplate')
 browser:SetSize(330,430);browser:SetPoint('RIGHT',win,'LEFT',-14,0)
 browser:SetFrameStrata('DIALOG');browser:SetMovable(true);browser:EnableMouse(true)
 browser:RegisterForDrag('LeftButton')
 browser:SetScript('OnDragStart',function(self) if not InCombatLockdown() then self:StartMoving() end end)
 browser:SetScript('OnDragStop',function(self) self:StopMovingOrSizing() end)
 browser:SetBackdrop({bgFile='Interface\\Buttons\\WHITE8X8',edgeFile='Interface\\Tooltips\\UI-Tooltip-Border',edgeSize=16})
 browser:SetBackdropColor(.045,.05,.07,.97)
 local r,g,b=accent();browser:SetBackdropBorderColor(r,g,b,1)
 local title=text(browser,'ALL CHARACTERS',16);title:SetPoint('TOPLEFT',17,-17);title:SetTextColor(r,g,b)
 local close=CreateFrame('Button',nil,browser,'UIPanelCloseButton');close:SetPoint('TOPRIGHT',-3,-3)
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
  if type(slot)=='number' then
   local icon=GetInventoryItemTexture and GetInventoryItemTexture('player',slot)
   b.icon:SetTexture(icon or 'Interface\\Icons\\INV_Misc_Bag_08')
   b:SetAlpha(icon and 1 or .5)
  else b.icon:SetTexture('Interface\\Icons\\INV_Misc_Bag_08');b:SetAlpha(.3) end
 end
end
local function buildBagPanel()
 if bagPanel then return end
 bagPanel=CreateFrame('Frame','ArmoryInventoryBagSlots',UIParent,'BackdropTemplate')
 bagPanel:SetSize(285,135);bagPanel:SetPoint('TOP',win,'BOTTOM',0,-8)
 bagPanel:SetFrameStrata('DIALOG');bagPanel:SetMovable(true);bagPanel:EnableMouse(true)
 bagPanel:RegisterForDrag('LeftButton')
 bagPanel:SetScript('OnDragStart',function(self) if not InCombatLockdown() then self:StartMoving() end end)
 bagPanel:SetScript('OnDragStop',function(self) self:StopMovingOrSizing() end)
 bagPanel:SetBackdrop({bgFile='Interface\\Buttons\\WHITE8X8',edgeFile='Interface\\Tooltips\\UI-Tooltip-Border',edgeSize=14})
 bagPanel:SetBackdropColor(.045,.05,.07,.97)
 local r,g,b=accent();bagPanel:SetBackdropBorderColor(r,g,b,1)
 local heading=text(bagPanel,'EQUIPPED BAGS',13);heading:SetPoint('TOPLEFT',12,-12);heading:SetTextColor(r,g,b)
 local close=CreateFrame('Button',nil,bagPanel,'UIPanelCloseButton');close:SetPoint('TOPRIGHT',-2,-2)
 for i=1,5 do
  local button=CreateFrame('Button',nil,bagPanel)
  button:SetSize(42,42);button:SetPoint('TOPLEFT',bagPanel,'TOPLEFT',12+(i-1)*53,-42)
  local icon=button:CreateTexture(nil,'ARTWORK');icon:SetAllPoints();button.icon=icon
  local label=text(button,i==5 and 'R' or tostring(i),10);label:SetPoint('BOTTOM',button,'BOTTOM',0,-13)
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
 if UISpecialFrames then table.insert(UISpecialFrames,bagPanel:GetName()) end
 if ns.LayoutManager then ns.LayoutManager:Register('InventoryBagSlots',bagPanel) end
end
local function toggleBagSlots()
 if selectedKey and selectedKey~=D:GetKey() then
  if bagPanel then bagPanel:Hide() end
  return
 end
 buildBagPanel()
 if bagPanel:IsShown() then bagPanel:Hide() else updateBagSlots();bagPanel:Show() end
end
local function chooseCharacter()
 buildBrowser()
 for _,b in ipairs(browserRows) do b:Hide() end
 local keys={}
 for key in pairs(D:GetCharacters()) do keys[#keys+1]=key end
 table.sort(keys)
 table.insert(keys,1,D:GetKey())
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
   button:ClearAllPoints();button:SetPoint('TOPLEFT',browser,'TOPLEFT',18,-47-(row-1)*29)
   button:SetText(key);button:SetScript('OnClick',function()
    selectedKey=key==D:GetKey() and nil or key
    W:Refresh()
   end)
   button:Show()
  end
 end
 browser:Show()
end
function W:Build()
 if win then return end
 win=CreateFrame('Frame','ArmoryInventoryWindow',UIParent,'BackdropTemplate')
 win:SetSize(500,565);win:SetPoint('CENTER',UIParent,'CENTER',230,0)
 win:SetFrameStrata('DIALOG');win:SetMovable(true);win:SetClampedToScreen(true);win:EnableMouse(true)
 win:RegisterForDrag('LeftButton');win:SetScript('OnDragStart',function(self)if not InCombatLockdown() then self:StartMoving() end end)
 win:SetScript('OnDragStop',function(self)self:StopMovingOrSizing()end)
 win:SetBackdrop({bgFile='Interface\\Buttons\\WHITE8X8',edgeFile='Interface\\Tooltips\\UI-Tooltip-Border',edgeSize=18,insets={left=6,right=6,top=6,bottom=6}})
 win:SetBackdropColor(.045,.05,.07,.96)
 local r,g,b=accent();win:SetBackdropBorderColor(r,g,b,1)
 titleText=text(win,'ARMORY  |  INVENTORY',17);local title=titleText;title:SetPoint('TOPLEFT',20,-17);title:SetTextColor(r,g,b)
 subtitle=text(win,'',10);subtitle:SetPoint('TOPLEFT',20,-43)
 currencyText=text(win,'',12);currencyText:SetPoint('BOTTOMRIGHT',-23,13)
 local close=CreateFrame('Button',nil,win,'UIPanelCloseButton');close:SetPoint('TOPRIGHT',-4,-4)
 modeButton=CreateFrame('Button',nil,win,'UIPanelButtonTemplate');modeButton:SetSize(112,24);modeButton:SetPoint('TOPLEFT',17,-66)
 modeButton:SetText('Categories')
 modeButton:SetScript('OnClick',function()
  mode=mode=='category' and 'unified' or 'category';db().mode=mode
  modeButton:SetText(mode=='category' and 'Categories' or 'Unified');W:Refresh()
 end)
 characterButton=CreateFrame('Button',nil,win,'UIPanelButtonTemplate');characterButton:SetSize(120,24)
 characterButton:SetPoint('LEFT',modeButton,'RIGHT',8,0);characterButton:SetText('All Characters')
 characterButton:SetScript('OnClick',chooseCharacter)
 search=CreateFrame('EditBox',nil,win,'InputBoxTemplate');search:SetSize(175,24)
 search:SetPoint('LEFT',characterButton,'RIGHT',13,0);search:SetAutoFocus(false)
 search:SetScript('OnTextChanged',function(self)filter=string.lower(self:GetText() or '');W:Refresh()end)
 search:SetScript('OnEscapePressed',function(self)self:ClearFocus()end)
 local bagButton=CreateFrame('Button',nil,win)
 bagButton:SetSize(22,22);bagButton:SetPoint('BOTTOMLEFT',win,'BOTTOMLEFT',17,10)
 local bagIcon=bagButton:CreateTexture(nil,'ARTWORK');bagIcon:SetAllPoints()
 bagIcon:SetTexture('Interface\\Icons\\INV_Misc_Bag_08')
 bagButton:SetScript('OnClick',toggleBagSlots)
 bagButton:SetScript('OnEnter',function(self) GameTooltip:SetOwner(self,'ANCHOR_RIGHT');GameTooltip:AddLine('Equipped Bag Slots');GameTooltip:Show() end)
 bagButton:SetScript('OnLeave',function()GameTooltip:Hide()end)
 scroll=CreateFrame('ScrollFrame',nil,win,'UIPanelScrollFrameTemplate')
 scroll:SetPoint('TOPLEFT',17,-105);scroll:SetPoint('BOTTOMRIGHT',-34,37)
 content=CreateFrame('Frame',nil,scroll);content:SetSize(445,200);scroll:SetScrollChild(content)
 win:SetScript('OnShow',function()W:Refresh()end)
 win:SetScript('OnHide',function()if browser then browser:Hide() end if bagPanel then bagPanel:Hide() end end)
 win:Hide()
 if ns.LayoutManager then ns.LayoutManager:Register('Inventory',win) end
 if UISpecialFrames then table.insert(UISpecialFrames,win:GetName()) end
 mode=db().mode or 'category';modeButton:SetText(mode=='category' and 'Categories' or 'Unified')
end
function W:Toggle()
 self:Build()
 if win:IsShown() then
  win:Hide()
  if browser then browser:Hide() end
  if bagPanel then bagPanel:Hide() end
 else win:Show() end
end
SLASH_ARMORYINVENTORY1='/armoryinventory'
SlashCmdList.ARMORYINVENTORY=function()W:Toggle()end
local events=CreateFrame('Frame');events:RegisterEvent('BAG_UPDATE_DELAYED');events:RegisterEvent('PLAYER_EQUIPMENT_CHANGED');events:RegisterEvent('PLAYER_REGEN_ENABLED')
events:SetScript('OnEvent',function()if win and win:IsShown() then W:Refresh() end if bagPanel and bagPanel:IsShown() then updateBagSlots() end end)

-- Experimental native bag toggle. Disabled by default, never alters keybindings.
-- Hooking after Blizzard's action allows a safe opt-out but is not a full secure replacement.
local handlingBagToggle=false
local function nativeBagToggle()
 if handlingBagToggle or not db().replaceBlizzardBags then return end
 if InCombatLockdown and InCombatLockdown() then return end
 handlingBagToggle=true
 W:Toggle()
 if type(CloseAllBags)=='function' then pcall(CloseAllBags) end
 handlingBagToggle=false
end
if type(ToggleAllBags)=='function' then hooksecurefunc('ToggleAllBags',nativeBagToggle) end
SLASH_ARMORYBAGREPLACE1='/armorybagreplace'
SlashCmdList.ARMORYBAGREPLACE=function(msg)
 msg=(msg or ''):lower():match('^%s*(.-)%s*$')
 if msg=='on' then db().replaceBlizzardBags=true
 elseif msg=='off' then db().replaceBlizzardBags=false end
 print('Armory experimental bag hotkey: '..(db().replaceBlizzardBags and 'ON' or 'OFF')..' (use /armorybagreplace on|off)')
end
