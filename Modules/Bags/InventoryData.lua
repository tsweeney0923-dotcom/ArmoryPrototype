-- Armory Inventory Data: account-wide cached snapshots; original implementation.
local _,ns=...
ns.InventoryData=ns.InventoryData or {}
local D=ns.InventoryData
local function secret(v) return type(issecretvalue)=='function' and issecretvalue(v) end
local function safe(v) if secret(v) then return nil end return v end
local function root()
 ArmoryPrototypeDB=ArmoryPrototypeDB or {}
 ArmoryPrototypeDB.inventoryCache=ArmoryPrototypeDB.inventoryCache or {schema=1,characters={}}
 return ArmoryPrototypeDB.inventoryCache
end
function D:GetKey()
 local name,realm=UnitFullName('player')
 name=safe(name) or 'Unknown';realm=safe(realm) or GetRealmName() or 'Unknown'
 return tostring(name)..'-'..tostring(realm)
end
function D:GetCharacters() return root().characters end
function D:GetCharacter(key) return root().characters[key] end
function D:GetCurrent() return self:GetCharacter(self:GetKey()) end
function D:Capture()
 if InCombatLockdown and InCombatLockdown() then return false end
 if not C_Container then return false end
 local key=self:GetKey()
 local old=root().characters[key] or {}
 local snapshot={name=UnitName('player'),realm=GetRealmName(),class=select(2,UnitClass('player')),
  updated=time(),bags={},bank=old.bank,bankUpdated=old.bankUpdated,
  money=old.money}
 -- Include backpack, equipped bags, and the dedicated Reagent Bag.
for bag = 0, 5 do
  local ok,n=pcall(C_Container.GetContainerNumSlots,bag)
  if ok and type(n)=='number' and not secret(n) and n>=0 then
   local slots={}
   for slot=1,math.min(n,100) do
    local success,item=pcall(C_Container.GetContainerItemInfo,bag,slot)
    if success and item and not secret(item.itemID) and type(item.itemID)=='number' then
     slots[slot]={id=item.itemID,count=safe(item.stackCount) or 1,
       icon=safe(item.iconFileID),name=safe(item.itemName),link=safe(item.hyperlink),
       quality=safe(item.quality)}
    end
   end
   snapshot.bags[bag]={size=n,slots=slots}
  end
 end
 if type(GetMoney)=='function' then
   local ok,m=pcall(GetMoney)
   if ok and type(m)=='number' and not secret(m) then snapshot.money=m end
  end
  root().characters[key]=snapshot
 return true
end
function D:GetItems(key)
 local c=self:GetCharacter(key or self:GetKey());local items={}
 if not c or not c.bags then return items end
 for bag,entry in pairs(c.bags) do
  for slot,item in pairs(entry.slots or {}) do
   items[#items+1]={bag=bag,slot=slot,id=item.id,count=item.count,icon=item.icon,
    name=item.name,link=item.link,quality=item.quality,offline=key and key~=self:GetKey()}
  end
 end
 table.sort(items,function(a,b) if a.bag~=b.bag then return a.bag<b.bag end return a.slot<b.slot end)
 return items
end
function D:SearchAll(term)
 term=string.lower(term or '');local results={}
 for key in pairs(self:GetCharacters()) do
  for _,item in ipairs(self:GetItems(key)) do
   if term=='' or string.find(string.lower(item.name or ''),term,1,true) then
    results[#results+1]={character=key,item=item}
   end
  end
 end
 return results
end
local event=CreateFrame('Frame')
for _,e in ipairs({'PLAYER_ENTERING_WORLD','BAG_UPDATE_DELAYED','PLAYER_REGEN_ENABLED'}) do event:RegisterEvent(e) end
local scheduled=false
local function queue()
 if scheduled then return end
 scheduled=true
 C_Timer.After(.4,function() scheduled=false;D:Capture() end)
end
event:SetScript('OnEvent',queue)
