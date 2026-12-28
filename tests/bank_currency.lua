local frames={}
CreateFrame=function()
 local frame={events={}}
 function frame:RegisterEvent(name) self.events[name]=true end
 function frame:SetScript(name,callback) self[name]=callback end
 frames[#frames+1]=frame
 return frame
end
ArmoryPrototypeDB={}
SlashCmdList={}
Enum={BankType={Character=1,Account=2}}
local now,active,money=100,2,nil
time=function() now=now+1;return now end
InCombatLockdown=function() return false end
BankFrame={
 GetActiveBankType=function() return active end,
 SetTab=function(_,bankType) active=bankType end
}
hooksecurefunc=function(object,name,callback)
 local original=object[name]
 object[name]=function(...)
  original(...)
  callback(...)
 end
end
C_Bank={
 CanViewBank=function() return true end,
 FetchPurchasedBankTabIDs=function() return {9} end,
 DoesBankTypeSupportMoneyTransfer=function() return true end,
 FetchDepositedMoney=function() return money end
}
C_Container={
 GetContainerNumSlots=function() return 1 end,
 GetContainerItemInfo=function() return nil end
}
local ns={InventoryData={GetKey=function() return 'Current-Realm' end}}
assert(loadfile('Modules/Bags/BankData.lua'))('ArmoryPrototype',ns)
local events=frames[1]
events.OnEvent(events,'BANKFRAME_OPENED')
local snapshot=ns.BankData:GetSnapshot(2)
assert(snapshot.money==nil, 'unavailable currency must not be recorded as zero')
money=123456
events.OnEvent(events,'ACCOUNT_MONEY')
snapshot=ns.BankData:GetSnapshot(2)
assert(snapshot.money==123456 and snapshot.moneyCapturedAt==snapshot.capturedAt)
local recorded=snapshot.moneyCapturedAt
active=1
money=999
assert(ns.BankData:Capture(2))
snapshot=ns.BankData:GetSnapshot(2)
assert(snapshot.money==123456 and snapshot.moneyCapturedAt==recorded,
 'unavailable currency must retain its last recorded value and timestamp')
money=0
BankFrame:SetTab(2)
snapshot=ns.BankData:GetSnapshot(2)
assert(snapshot.money==0 and snapshot.moneyCapturedAt==snapshot.capturedAt,
 'switching to Warband must capture a verified zero balance')
money=500
events.OnEvent(events,'ACCOUNT_MONEY')
assert(ns.BankData:GetSnapshot(2).money==500, 'money changes should update the snapshot')
C_Bank.FetchDepositedMoney=function() error('unavailable') end
assert(ns.BankData:Capture(2))
assert(ns.BankData:GetSnapshot(2).money==500)
C_Container.GetContainerItemInfo=function()
 return {itemID=123,stackCount=3,itemName='Bank item',hyperlink='item:123',quality=2}
end
C_Item={GetItemInfo=function()
 return 'Bank item','item:123',2,1,1,'Armor','Misc',20,'INVTYPE_HEAD',98765,1,4,0
end}
assert(ns.BankData:Capture(2))
local bankItem=ns.BankData:GetSnapshot(2).tabs[9].slots[1]
assert(bankItem.icon==98765 and bankItem.count==3,
 'bank metadata fallback must use the icon return, not the equipment slot')
events.OnEvent(events,'BANKFRAME_CLOSED')
assert(not ns.BankData:Capture(2), 'closed banks must not be captured')
print('Bank currency snapshot tests passed.')
