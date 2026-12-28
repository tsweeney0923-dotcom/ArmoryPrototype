local oldPrint=print
local messages,frames,pending={},{},{}
local balance,cost,repairs,sales=100000,500,0,0
local repairResult='success'
print=function(message) messages[#messages+1]=message end
issecretvalue=function(value) return value=='secret' end
InCombatLockdown=function() return false end
UIParent={}
STANDARD_TEXT_FONT='font'
CreateFrame=function()
 local f={events={}}
 function f:RegisterEvent(event) self.events[event]=true end
 function f:SetScript(name,callback) self[name]=callback end
 function f:CreateFontString()
  return setmetatable({},{__index=function() return function() end end})
 end
 setmetatable(f,{__index=function() return function() end end})
 frames[#frames+1]=f
 return f
end
C_Timer={After=function(_,callback) pending[#pending+1]=callback end}
MerchantFrame={IsShown=function() return true end}
C_Container={
 GetContainerNumSlots=function() return 1 end,
 GetContainerItemInfo=function() return {itemID=123,stackCount=1,quality=0,isLocked=false,hasNoValue=false} end,
 GetContainerItemLink=function() return 'item:123' end,
 UseContainerItem=function() sales=sales+1 end,
}
CanMerchantRepair=function() return true end
GetRepairAllCost=function() return cost,true end
GetMoney=function() return balance end
RepairAllItems=function()
 repairs=repairs+1
 if repairResult=='success' then balance=balance-cost;cost=0 end
end
ArmoryPrototypeDB={}
local ns={InventoryData={GetBagSnapshot=function()
 local bags={}
 for bag=0,5 do bags[bag]={size=bag==0 and 1 or 0,slots={}} end
 return bags,false
end},JunkManager={
 GetPreferences=function() return {} end,
 EvaluateSlot=function(_,bag,slot) return {bag=bag,slot=slot} end,
 Revalidate=function(_,candidate) return candidate end,
}}
loadfile('Core/EnhancedQoL.lua')('ArmoryPrototype',ns)
local q=ns.EnhancedQoL
local events=frames[1]
local function fire(event) events.OnEvent(events,event) end
local function flush()
 local current=pending
 pending={}
 for _,callback in ipairs(current) do callback() end
end
local function output()
 return table.concat(messages,'\n')
end

q:SetSellGrey(true)
q:SetRepairMode('personal')
fire('MERCHANT_SHOW')
fire('MERCHANT_SHOW')
assert(repairs==1,'repeated show events must not repeat a repair request')
flush()
assert(sales==6,'automatic junk selling must remain enabled')
balance=balance+20000
fire('MERCHANT_CLOSED')
assert(output():find('Repairs: 0g 5s 0c reconciled personal spending',1,true))
assert(#messages==1 and not output():find('Junk sold:',1,true),
 'unattributed sales and unrelated money must not become fabricated revenue')

messages={}
q:SetSellGrey(false)
cost=500
repairResult='unchanged'
fire('MERCHANT_SHOW')
flush()
assert(sales==6,'automatic selling must remain off')
fire('MERCHANT_CLOSED')
assert(#messages==0,'an unconfirmed repair must not create a transaction summary')
assert(not output():find('reconciled personal',1,true))

messages={}
cost=500
repairResult='success'
fire('MERCHANT_SHOW')
fire('MERCHANT_CLOSED')
assert(output():find('Repairs: 0g 5s 0c reconciled personal spending',1,true),
 'a fresh session must reconcile independently')

messages={}
cost=500
RepairAllItems=function() repairs=repairs+1;cost='secret' end
fire('MERCHANT_SHOW')
fire('MERCHANT_CLOSED')
assert(#messages==0,'restricted results must not create a transaction summary')

print=oldPrint
print('Merchant accounting tests passed.')
