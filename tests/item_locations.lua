local namespace={}
local callbacks,lines={},{}
local revision=1
local characters={
 ['Me-Realm']={
  updated=100,bags={[0]={slots={[1]={id=42,count=3},[2]={id=42,count=2},[3]={id=42}}}},
  bank={capturedAt=90,tabs={[1]={slots={[1]={id=42,count=7}}}}}
 },
 ['Alt-Realm']={updated=80,bags={[0]={slots={[1]={id=42,count=4}}}}},
 ['Missing-Realm']={bags={}}
}
local warband={capturedAt=70,tabs={[1]={slots={[1]={id=42,count=8}}}}}
namespace.InventoryData={
 GetRevision=function() return revision end,
 GetCharacters=function() return characters end,
 GetKey=function() return 'Me-Realm' end
}
namespace.BankData={GetWarbandSnapshot=function() return warband end}
ArmoryPrototypeDB={}
C_Timer={After=function(_,callback) callbacks[#callbacks+1]=callback end}
GameTooltip={AddLine=function(_,line) lines[#lines+1]=line end}
date=function(_,stamp) return 'time-'..stamp end
local chunk=assert(loadfile('Modules/Bags/ItemLocations.lua'))
chunk('ArmoryPrototype',namespace)
local locations=namespace.ItemLocations
assert(not locations:GetPreferences().enabled)
assert(locations:SetPreference('enabled',true))
assert(locations:SetPreference('otherCharacters',false))
assert(not locations:GetPreferences().otherCharacters)
locations:Append({id=42},true)
local joined=table.concat(lines,'|')
assert(joined:find('Current Character Bags: at least 5 %(LIVE%)'))
assert(joined:find('Current Character Bank: 7 %(CACHED; time%-90%)'))
assert(joined:find('Warband Bank: 8 %(CACHED; time%-70%)'))
assert(not joined:find('Alt%-Realm'))
assert(select(2,joined:gsub('Warband Bank',''))==1, 'Warband must not be duplicated')
assert(locations:SetPreference('otherCharacters',true))
assert(locations:SetPreference('warband',false))
lines={}
locations:Append({id=42},false)
joined=table.concat(lines,'|')
assert(joined:find('Alt%-Realm Bags: 4 %(CACHED; time%-80%)'))
assert(not joined:find('Warband Bank'))
assert(locations:SetPreference('cachedBanks',false))
assert(locations:SetPreference('showAge',false))
lines={}
locations:Append({id=42},false)
joined=table.concat(lines,'|')
assert(not joined:find('Character Bank') and joined:find('Alt%-Realm Bags: 4 %(CACHED%)'))
assert(locations:SetPreference('cachedBanks',true))
for i=1,100 do characters['Alt-Realm'].bags[0].slots[i+1]={id=42,count=1} end
revision=revision+1
lines={}
local ready=false
locations:Append({id=42},false,function() ready=true end)
assert(#callbacks>0 and not ready, 'large indexes must build incrementally')
while #callbacks>0 do table.remove(callbacks,1)() end
assert(ready)
lines={}
locations:Append({id=42},false)
assert(table.concat(lines,'|'):find('Alt%-Realm Bags: 104'), 'revision changes must rebuild counts')
characters['Alt-Realm'].bags[0].slots[102]={count=2}
revision=revision+1
locations:Append({id=42},false)
while #callbacks>0 do table.remove(callbacks,1)() end
lines={}
locations:Append({id=42},false)
assert(table.concat(lines,'|'):find('Alt%-Realm Bags: at least 104'),
 'unidentified cache records must make known counts partial')
revision=revision+1
ready=false
locations:Append({id=42},false,function() ready=true end)
assert(#callbacks>0 and not ready)
characters['Alt-Realm'].bags[0].slots[103]={id=42,count=3}
revision=revision+1
while #callbacks>0 do table.remove(callbacks,1)() end
assert(ready, 'a changed source must restart and finish the index')
lines={}
locations:Append({id=42},false)
assert(table.concat(lines,'|'):find('Alt%-Realm Bags: at least 107'))
ArmoryPrototypeDB.inventoryUI.itemLocations.unknownField='preserve'
locations:ResetPreferences()
assert(not locations:GetPreferences().enabled and locations:GetPreferences().warband)
assert(ArmoryPrototypeDB.inventoryUI.itemLocations.unknownField=='preserve')
print('Item location tests passed.')
