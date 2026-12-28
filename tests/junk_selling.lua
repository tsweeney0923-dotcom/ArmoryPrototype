local frames, pending, sold = {}, {}, {}
local visible, calls, armed, metadataReady = true, {}, false, false
local slots = {
 [0] = {
  [1]={itemID=101,stackCount=2,quality=0,isLocked=false,hasNoValue=false},
  [2]={itemID=102,stackCount=1,quality=0,isLocked=false,hasNoValue=false},
  [3]={itemID=103,stackCount=1,quality=0,isLocked=false,hasNoValue=false},
  [4]={itemID=104,stackCount=1,quality=0,isLocked=false,hasNoValue=false},
  [5]={itemID=105,stackCount=1,quality=2,isLocked=false,hasNoValue=false},
  [6]={itemID=106,stackCount=1,quality=0,isLocked=false,hasNoValue=false},
  [7]={itemID=109,stackCount=1,quality=0,isLocked=false,hasNoValue=false},
 },
 [5] = {[1]={itemID=107,stackCount=1,quality=0,isLocked=false,hasNoValue=false}},
}
issecretvalue=function() return false end
InCombatLockdown=function() return false end
MerchantFrame={IsShown=function() return visible end}
UIParent={}
STANDARD_TEXT_FONT='font'
CreateFrame=function()
 local frame={}
 function frame:RegisterEvent() end
 function frame:SetScript(name,callback) self[name]=callback end
 function frame:CreateFontString() return setmetatable({},{__index=function() return function() end end}) end
 setmetatable(frame,{__index=function() return function() end end})
 frames[#frames+1]=frame
 return frame
end
C_Timer={After=function(_,callback) pending[#pending+1]=callback end}
Enum={ItemClass={Questitem=12}}
C_Container={
 GetContainerNumSlots=function(bag) return bag==0 and 7 or bag==5 and 1 or 0 end,
 GetContainerItemInfo=function(bag,slot)
  local key=bag..':'..slot
  calls[key]=(calls[key] or 0)+1
  if armed and key=='0:2' and calls[key]==2 then
   slots[0][2]={itemID=108,stackCount=1,quality=0,isLocked=false,hasNoValue=false}
  end
  return slots[bag] and slots[bag][slot]
 end,
 GetContainerItemLink=function(bag,slot)
  local item=slots[bag] and slots[bag][slot]
  return item and 'item:'..item.itemID
 end,
 GetContainerItemQuestInfo=function(bag,slot)
  local item=slots[bag][slot]
  return {isQuestItem=item.itemID==104,isActive=false}
 end,
 GetContainerItemEquipmentSetInfo=function(bag,slot) return slots[bag][slot].itemID==109 end,
 UseContainerItem=function(bag,slot)
  sold[#sold+1]=slots[bag][slot].itemID
  slots[bag][slot]=nil
 end,
}
C_Item={
 GetItemInfo=function(link)
  local id=tonumber(link:match('%d+'))
  local price=(id~=106 or metadataReady) and 10 or nil
  return 'Item',link,0,1,1,'Misc','Junk',20,'',1,price,15
 end,
 RequestLoadItemDataByID=function() end,
}
ArmoryPrototypeDB={}
local ns={}
assert(loadfile('Modules/Bags/JunkManager.lua'))('ArmoryPrototype',ns)
assert(ns.JunkManager:SetProtected(103,true))
assert(ns.JunkManager:SetManualJunk(105,true))
assert(loadfile('Core/EnhancedQoL.lua'))('ArmoryPrototype',ns)
ns.EnhancedQoL:SetSellGrey(true)
local function fire(event,...) frames[1].OnEvent(frames[1],event,...) end
local function flush()
 local callbacks=pending
 pending={}
 for _,callback in ipairs(callbacks) do callback() end
end
fire('MERCHANT_SHOW')
fire('MERCHANT_SHOW')
calls={}
armed=true
flush()
assert(#sold==2 and sold[1]==101 and sold[2]==107,
 'only unchanged, verified ordinary junk from player and reagent bags may be sold')
assert(slots[0][7] and slots[0][7].itemID==109,'equipment-set items must remain unsold')
fire('MERCHANT_CLOSED')
assert(ns.JunkManager:SetAllowManual(true))
calls={}
armed=false
slots[0][2]=nil
fire('MERCHANT_SHOW')
flush()
assert(#sold==3 and sold[3]==105,'manual non-grey selling requires a separate opt-in')
metadataReady=true
fire('ITEM_DATA_LOAD_RESULT',106,true)
flush()
assert(#sold==3 and slots[0][6], 'metadata completion must not start a second sale in the same session')
fire('MERCHANT_CLOSED')
fire('MERCHANT_SHOW')
flush()
assert(#sold==4 and sold[4]==106,'resolved items must be reconsidered in the next merchant session')
fire('MERCHANT_CLOSED')
slots={[0]={}}
for slot=1,20 do
 slots[0][slot]={itemID=200+slot,stackCount=slot,quality=0,isLocked=false,hasNoValue=false}
end
local getSlots=C_Container.GetContainerNumSlots
C_Container.GetContainerNumSlots=function(bag) return bag==0 and 20 or 0 end
calls={}
fire('MERCHANT_SHOW')
fire('MERCHANT_SHOW')
flush()
assert(#sold==24,'all 20 eligible stacks must be submitted without a per-visit cap')
for slot=1,20 do
 assert(sold[4+slot]==200+slot and slots[0][slot]==nil,
  'each eligible stack must be submitted exactly once')
end
C_Container.GetContainerNumSlots=getSlots
fire('MERCHANT_CLOSED')
print('Independent junk-selling integration tests passed.')
