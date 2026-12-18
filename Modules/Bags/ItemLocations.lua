local _,ns=...
local L={}
ns.ItemLocations=L

local cachedRevision,cachedIndex,build
local defaults={enabled=false,otherCharacters=true,cachedBanks=true,warband=true,showAge=true}

local function secret(value)
 return type(issecretvalue)=='function' and issecretvalue(value)
end
local function preferences()
 ArmoryPrototypeDB=ArmoryPrototypeDB or {}
 if type(ArmoryPrototypeDB.inventoryUI)~='table' then ArmoryPrototypeDB.inventoryUI={} end
 local cfg=ArmoryPrototypeDB.inventoryUI
 if type(cfg.itemLocations)~='table' then cfg.itemLocations={} end
 return cfg.itemLocations
end
function L:GetPreferences()
 local saved=preferences()
 local result={}
 for key,default in pairs(defaults) do
  if type(saved[key])=='boolean' then result[key]=saved[key] else result[key]=default end
 end
 return result
end
function L:SetPreference(key,value)
 if defaults[key]==nil or type(value)~='boolean' then return false,'Invalid item location setting.' end
 preferences()[key]=value
 return true
end
function L:ResetPreferences()
 local saved=preferences()
 for key in pairs(defaults) do saved[key]=nil end
end

local function revision()
 local data=ns.InventoryData
 return data and data.GetRevision and data:GetRevision() or 0
end
local function buildIndex(checkpoint)
 local index={}
 local function add(item,character,kind,updated)
  if secret(item) or type(item)~='table' then return end
  local id,count=item.id,item.count
  if secret(id) or type(id)~='number' or id<=0 or id%1~=0 then return end
  local entries=index[id]
  if not entries then entries={};index[id]=entries end
  local key=kind..'\001'..character
  local entry=entries[key]
  if not entry then
   entry={character=character,kind=kind,count=0,updated=updated}
   entries[key]=entry
  end
  if secret(count) or type(count)~='number' or count<=0 or count%1~=0 then
   entry.partial=true
  else
   entry.count=entry.count+count
  end
  return id
 end
 local function scanSnapshot(snapshot,character,kind,updated)
  if secret(snapshot) or type(snapshot)~='table' then return end
  local tabs=kind=='bags' and snapshot.bags or snapshot.tabs
  if secret(tabs) or type(tabs)~='table' then return end
  local seen,incomplete={},false
  for _,tab in pairs(tabs) do
   if not secret(tab) and type(tab)=='table' and not secret(tab.slots) and type(tab.slots)=='table' then
    for _,item in pairs(tab.slots) do
     local id=add(item,character,kind,updated)
     if id then seen[id]=true else incomplete=true end
     checkpoint()
    end
   else incomplete=true end
   checkpoint()
  end
  if incomplete then
   local key=kind..'\001'..character
   for id in pairs(seen) do index[id][key].partial=true;checkpoint() end
  end
 end
 local data=ns.InventoryData
 local characters=data and data.GetCharacters and data:GetCharacters() or {}
 if secret(characters) or type(characters)~='table' then characters={} end
 for character,record in pairs(characters) do
  if not secret(character) and type(character)=='string' and not secret(record) and type(record)=='table' then
   scanSnapshot(record,character,'bags',record.updated)
   local bank=record.bank
   if not secret(bank) and type(bank)=='table' then
    scanSnapshot(bank,character,'bank',bank.capturedAt)
   end
  end
  checkpoint()
 end
 local bank=ns.BankData and ns.BankData.GetWarbandSnapshot and ns.BankData:GetWarbandSnapshot()
 if not secret(bank) and type(bank)=='table' then
  scanSnapshot(bank,'Warband','warband',bank.capturedAt)
 end
 return index
end

function L:Get(itemID,onReady)
 local current=revision()
 if cachedIndex and cachedRevision==current then return cachedIndex[itemID] end
 if build and build.revision==current then build.onReady=onReady;return nil end
 local state={revision=current,onReady=onReady}
 build=state
 local deferred=false
 local worker=coroutine.create(function()
  return buildIndex(function() coroutine.yield() end)
 end)
 local function step()
  if build~=state then return end
  if revision()~=state.revision then
   build=nil
   L:Get(itemID,state.onReady)
   if cachedIndex and cachedRevision==revision() and state.onReady then state.onReady() end
   return
  end
  repeat
   for _=1,40 do
    local ok,result=coroutine.resume(worker)
    if not ok then build=nil;error(result) end
    if coroutine.status(worker)=='dead' then
     cachedRevision,cachedIndex=state.revision,result
     build=nil
     if deferred and state.onReady then state.onReady() end
     return
    end
   end
   if C_Timer and type(C_Timer.After)=='function' then
    deferred=true
    C_Timer.After(0,step)
    return
   end
  until build~=state
 end
 step()
 if cachedIndex and cachedRevision==current then return cachedIndex[itemID] end
 return nil
end

function L:Append(item,liveBags,onReady)
 local opts=self:GetPreferences()
 if not opts.enabled or secret(item) or type(item)~='table'
  or secret(item.id) or type(item.id)~='number' then return end
 local entries=self:Get(item.id,onReady)
 if not entries then
  if not cachedIndex or cachedRevision~=revision() then GameTooltip:AddLine('Item locations: loading...',.75,.75,.75) end
  return
 end
 local current=ns.InventoryData and ns.InventoryData.GetKey and ns.InventoryData:GetKey()
 local lines={}
 for _,entry in pairs(entries) do
  local isCurrent=entry.character==current
  if (entry.kind=='warband' and opts.warband)
   or (entry.kind=='bank' and opts.cachedBanks and (isCurrent or opts.otherCharacters))
   or (entry.kind=='bags' and (isCurrent or opts.otherCharacters)) then
   local label
   if entry.kind=='warband' then label='Warband Bank'
   elseif entry.kind=='bank' then label=(isCurrent and 'Current Character' or entry.character)..' Bank'
   else label=(isCurrent and 'Current Character' or entry.character)..' Bags' end
   local status=entry.kind=='bags' and isCurrent and liveBags and 'LIVE' or 'CACHED'
   local age=''
   if opts.showAge and status=='CACHED' then
    if not secret(entry.updated) and type(entry.updated)=='number' and type(date)=='function' then
     local ok,formatted=pcall(date,'%Y-%m-%d %H:%M',entry.updated)
     age=ok and type(formatted)=='string' and ('; '..formatted) or '; last seen unknown'
    else age='; last seen unknown' end
   end
   local count=entry.partial and (entry.count>0 and ('at least '..entry.count) or 'unknown') or tostring(entry.count)
   lines[#lines+1]=label..': '..count..' ('..status..age..')'
  end
 end
 if #lines>0 then
  table.sort(lines)
  GameTooltip:AddLine(' ')
  GameTooltip:AddLine('ITEM LOCATIONS',1,.82,.4)
  for _,line in ipairs(lines) do GameTooltip:AddLine(line,.85,.85,.85) end
 end
end
