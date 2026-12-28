-- Armory shared category engine: one profile-owned category configuration used by
-- Inventory, Character Bank, Warband Bank and cached Account Inventory views.
-- Presentation only: nothing here moves, sells, or modifies items. Cached views read
-- the active viewer's profile and never modify the viewed character's data.
local _,ns=...
local C=ns.InventoryCategories
if not C then return end

local builtinClassify=C.Classify
C.builtinOrder=C.order
C.SORT_MODES={'default','name','quality','count','ilvl'}
local SORT_VALID={default=true,name=true,quality=true,count=true,ilvl=true}
local MAX_CUSTOM,MAX_ASSIGNMENTS,MAX_NAME,MAX_RULE,MAX_IMPORT=60,2000,24,200,60000
local EXPORT_HEADER='ARMORYCATEGORIES1'
local QUALITY_NAMES={poor=0,junk=0,common=1,uncommon=2,rare=3,epic=4,legendary=5,artifact=6,heirloom=7}

local function secret(v) return type(issecretvalue)=='function' and issecretvalue(v)==true end
function C:InvalidateSearchMetadata(reference)
 if ns.ItemClassification then
  return ns.ItemClassification:Invalidate(reference)
 end
end
local metadataEvents=CreateFrame('Frame')
metadataEvents:RegisterEvent('BAG_UPDATE_DELAYED')
metadataEvents:RegisterEvent('BANK_TABS_CHANGED')
metadataEvents:RegisterEvent('PLAYERBANKSLOTS_CHANGED')
metadataEvents:RegisterEvent('PLAYER_ACCOUNT_BANK_TAB_SLOTS_CHANGED')
metadataEvents:SetScript('OnEvent',function() C:InvalidateSearchMetadata() end)
local function isBuiltin(name)
 if C.legacyAliases and C.legacyAliases[name] then return true end
 for _,builtin in ipairs(C.builtinOrder) do if builtin==name then return true end end
 return false
end
local function newStore()
 return {custom={},assignments={},order={},pinned={},hidden={},collapsed={},subgroups={},sort={}}
end
local function normalizeStore(store)
 for key in pairs(newStore()) do
  if type(store[key])~='table' then store[key]={} end
 end
 return store
end
local function settingValue(values,name)
 local value=values[name]
 if value~=nil then return value end
 for alias,target in pairs(C.legacyAliases or {}) do
  if target==name and values[alias]~=nil then return values[alias] end
 end
 return nil
end
local function clearLegacySettings(values,name)
 for alias,target in pairs(C.legacyAliases or {}) do
  if target==name then values[alias]=nil end
 end
end
local EMPTY=newStore()
local sessionCollapsed={}
local revision=0
function C:GetCategoryRevision() return revision end

local function profileName()
 local pm=ns.ProfileManager
 return pm and pm.GetActiveProfileName and pm:GetActiveProfileName() or 'Default'
end
local function inventoryDB()
 ArmoryPrototypeDB=ArmoryPrototypeDB or {}
 if type(ArmoryPrototypeDB.inventoryUI)~='table' then ArmoryPrototypeDB.inventoryUI={mode='category',scale=1} end
 return ArmoryPrototypeDB.inventoryUI
end

-- Read access never creates storage. Default always reads the built-in defaults.
function C:GetCategoryConfig()
 local name=profileName()
 if name=='Default' then return EMPTY end
 local cfg=ArmoryPrototypeDB and ArmoryPrototypeDB.inventoryUI
 local map=type(cfg)=='table' and cfg.profileCategories
 local store=type(map)=='table' and map[name]
 if type(store)~='table' then return EMPTY end
 return normalizeStore(store)
end

local function mutate(fn)
 local name,message=C.ActiveEditableProfile()
 if not name then return false,message end
 local cfg=inventoryDB()
 if type(cfg.profileCategories)~='table' then cfg.profileCategories={} end
 if type(cfg.profileCategories[name])~='table' then cfg.profileCategories[name]=newStore() end
 local store=normalizeStore(cfg.profileCategories[name])
 local ok,err=fn(store,name,cfg)
 if ok==false then return false,err end
 revision=revision+1
 return true
end

local sessionViewModes={}
function C:GetViewMode()
 local mode=sessionViewModes[profileName()] or self:GetLayoutSettings().viewMode
 if mode=='legacy' then mode=inventoryDB().mode end
 if mode=='unified' then return mode end
 return 'category'
end
function C:SetViewMode(mode)
 if mode~='category' and mode~='unified' then return false,'Invalid inventory view.' end
 local ok,message=self:SetLayoutOption('viewMode',mode)
 local name=profileName()
 if ok then sessionViewModes[name]=nil else sessionViewModes[name]=mode end
 return ok,message
end

function C:PackCategoryBlocks(blocks,viewportWidth,horizontalSpacing,verticalSpacing)
 if ns.CategoryPacking and ns.CategoryPacking.Pack then
  return ns.CategoryPacking:Pack(blocks,viewportWidth,horizontalSpacing,verticalSpacing)
 end
 local placed,totalHeight={},0
 for index,block in ipairs(blocks) do
  local bestX,bestY=0,math.huge
  local candidates={0}
  for _,other in ipairs(placed) do
   candidates[#candidates+1]=other.x+other.width+horizontalSpacing
  end
  for _,x in ipairs(candidates) do
   if x+block.width<=viewportWidth then
    local y=0
    for _,other in ipairs(placed) do
     if x<other.x+other.width+horizontalSpacing
      and x+block.width+horizontalSpacing>other.x then
      y=math.max(y,other.y+other.height+verticalSpacing)
     end
    end
    if y<bestY or (y==bestY and x<bestX) then bestX,bestY=x,y end
   end
  end
  local position={x=bestX,y=bestY,width=block.width,height=block.height}
  placed[index]=position
  totalHeight=math.max(totalHeight,bestY+block.height)
 end
 return placed,totalHeight
end

-- ===== names and ordering =====
function C:CategoryExists(name)
 if isBuiltin(name) then return true end
 for _,def in ipairs(self:GetCategoryConfig().custom) do if def.name==name then return true end end
 return false
end
function C:IsBuiltin(name) return isBuiltin(name) end
function C:IsCustom(name)
 for _,def in ipairs(self:GetCategoryConfig().custom) do if def.name==name then return def end end
 return nil
end
local function baseOrder(cfg)
 local all,seen={},{}
 local function add(name)
  if type(name)=='string' and not seen[name] then seen[name]=true;all[#all+1]=name end
 end
 local existing={}
 for _,name in ipairs(C.builtinOrder) do existing[name]=true end
 for _,def in ipairs(cfg.custom) do existing[def.name]=true end
 for _,name in ipairs(cfg.order) do
  local mapped=existing[name] and name or (C.legacyAliases and C.legacyAliases[name])
  if mapped and existing[mapped] then add(mapped) end
 end
 for _,name in ipairs(C.builtinOrder) do add(name) end
 for _,def in ipairs(cfg.custom) do add(def.name) end
 return all
end
-- Display order: pinned categories first, then the saved order.
function C:GetAllNames()
 local cfg=self:GetCategoryConfig()
 local base=baseOrder(cfg)
 local pinned,rest={},{}
 for _,name in ipairs(base) do
  if settingValue(cfg.pinned,name) then pinned[#pinned+1]=name else rest[#rest+1]=name end
 end
 for _,name in ipairs(rest) do pinned[#pinned+1]=name end
 return pinned
end
function C:IsHidden(name)
 return name~='Other' and name~='Miscellaneous' and name~='Unclassified'
  and settingValue(self:GetCategoryConfig().hidden,name)==true
end
function C:GetOrder()
 local visible={}
 for _,name in ipairs(self:GetAllNames()) do
  if not self:IsHidden(name) then visible[#visible+1]=name end
 end
 return visible
end
function C:IsPinned(name) return settingValue(self:GetCategoryConfig().pinned,name)==true end
function C:GetPriority(name)
 local def=self:IsCustom(name)
 return def and tonumber(def.priority) or 0
end
function C:GetRule(name)
 local def=self:IsCustom(name)
 return def and def.rule or ''
end
function C:GetSortMode(name)
 local mode=settingValue(self:GetCategoryConfig().sort,name)
 return SORT_VALID[mode] and mode or 'default'
end
function C:IsCollapsed(name)
 local cfg=self:GetCategoryConfig()
 if cfg~=EMPTY then return settingValue(cfg.collapsed,name)==true end
 return settingValue(sessionCollapsed,name)==true
end
function C:SetCollapsed(name,value)
 if not self:CategoryExists(name) then return false end
 local ok=mutate(function(store)
  clearLegacySettings(store.collapsed,name)
  store.collapsed[name]=value==true or nil
 end)
 if not ok then
  clearLegacySettings(sessionCollapsed,name)
  sessionCollapsed[name]=value==true or nil
  revision=revision+1
 end
 return true
end
local sessionSubgroups={}
local function subgroupKey(category,group)
 return 'subgroup:'..#category..':'..category..group
end
function C:IsSubgroupCollapsed(category,group)
 local key=subgroupKey(category,group)
 local session=sessionSubgroups[profileName()]
 if session and session[key]~=nil then return session[key] end
 local cfg=self:GetCategoryConfig()
 if cfg~=EMPTY then return cfg.subgroups[key]==true end
 return false
end
function C:SetSubgroupCollapsed(category,group,value)
 if not self:CategoryExists(category) or type(group)~='string' or group=='' then return false end
 local key=subgroupKey(category,group)
 local ok=mutate(function(store) store.subgroups[key]=value==true or nil end)
 local profile=profileName()
 if ok then
  if sessionSubgroups[profile] then sessionSubgroups[profile][key]=nil end
 else
  sessionSubgroups[profile]=sessionSubgroups[profile] or {}
  sessionSubgroups[profile][key]=value==true
  revision=revision+1
 end

 return true
end

local function allItemsGroupCategory(grouping)
 return '\1AllItems:'..grouping
end
function C:IsAllItemsGroupCollapsed(grouping,group)
 return self:IsSubgroupCollapsed(allItemsGroupCategory(grouping),group)
end
function C:SetAllItemsGroupCollapsed(grouping,group,value)
 if type(grouping)~='string' or type(group)~='string' or group=='' then return false end
 local category=allItemsGroupCategory(grouping)
 local key=subgroupKey(category,group)
 local ok=mutate(function(store) store.subgroups[key]=value==true or nil end)
 local profile=profileName()
 if ok then
  if sessionSubgroups[profile] then sessionSubgroups[profile][key]=nil end
 else
  sessionSubgroups[profile]=sessionSubgroups[profile] or {}
  sessionSubgroups[profile][key]=value==true
  revision=revision+1
 end
 return true
end

local function validateName(name,current)
 if type(name)~='string' then return nil,'Enter a category name.' end
 name=name:gsub('^%s+',''):gsub('%s+$','')
 if name=='' then return nil,'Enter a category name.' end
 if #name>MAX_NAME then return nil,'Category names are limited to '..MAX_NAME..' characters.' end
 if name:find('[%c|]') then return nil,'Category names cannot contain control characters or |.' end
 local lowered=name:lower()
 for _,existing in ipairs(C:GetAllNames()) do
  if existing~=current and existing:lower()==lowered then return nil,'A category named "'..existing..'" already exists.' end
 end
 for alias in pairs(C.legacyAliases or {}) do
  if alias~=current and alias:lower()==lowered then return nil,'A category named "'..alias..'" is reserved for compatibility.' end
 end
 return name
end

-- ===== rules =====
local FIELDS={name=true,type=true,subtype=true,slot=true}
local function parseTerm(raw)
 local term=raw:gsub('^%s+',''):gsub('%s+$',''):lower()
 if term=='' then return nil end
 local field,op,value=term:match('^(ilvl)%s*([<>=]*)%s*(%d+)$')
 if field then
  if op=='' then op='=' end
  if op~='=' and op~='>' and op~='<' and op~='>=' and op~='<=' then return false,'Bad comparison in "'..term..'".' end
  return {field='ilvl',op=op,value=tonumber(value)}
 end
 field,op,value=term:match('^(quality)%s*([<>=]*)%s*(%S+)$')
 if field then
  if op=='' then op='=' end
  if op~='=' and op~='>' and op~='<' and op~='>=' and op~='<=' then return false,'Bad comparison in "'..term..'".' end
  local number=tonumber(value) or QUALITY_NAMES[value]
  if not number then return false,'Unknown quality "'..value..'".' end
  return {field='quality',op=op,value=number}
 end
 if term:match('^ilvl') then return false,'Use ilvl>=N, ilvl<=N or ilvl=N.' end
 local prefix,rest=term:match('^(%a+):(.+)$')
 if prefix then
  if not FIELDS[prefix] then return false,'Unknown field "'..prefix..':" (use name, type, subtype, slot).' end
  return {field=prefix,value=rest:gsub('^%s+','')}
 end
 return {field='any',value=term}
end
local function parseRule(rule)
 local terms={}
 if type(rule)~='string' then return terms end
 for raw in rule:gmatch('[^;]+') do
  local term,err=parseTerm(raw)
  if term==false then return nil,err end
  if term then terms[#terms+1]=term end
 end
 return terms
end
local function searchRule(rule)
 if type(rule)~='string' then return nil end
 local prefix,query=rule:match('^%s*(%a+)%s*:%s*(.-)%s*$')
 if prefix and prefix:lower()=='search' then return query end
 return nil
end
function C:ValidateRule(rule)
 if type(rule)~='string' then return false,'Enter a rule.' end
 if #rule>MAX_RULE then return false,'Rules are limited to '..MAX_RULE..' characters.' end
 if rule:find('[%c|]') then return false,'Rules cannot contain control characters or |.' end
 local query=searchRule(rule)
 if query~=nil then
  local matcher,err=self:CompileSearch(query,true)
  if not matcher then return false,err end
  return true
 end
 local terms,err=parseRule(rule)
 if not terms then return false,err end
 if #terms==0 then return false,'A rule needs at least one term.' end
 return true
end

local function itemFields(item)
 local fields={}
 local name=item.name
 if type(name)=='string' and not secret(name) then fields.name=name:lower() end
 local quality=item.quality
 if type(quality)=='number' and not secret(quality) then fields.quality=quality end
 local id=item.id
 if type(id)=='number' and not secret(id) then
  local facts=ns.ItemClassification and ns.ItemClassification:GetItemFacts(item)
  if facts then
   if not fields.name and type(facts.itemName)=='string' then fields.name=facts.itemName:lower() end
   if fields.quality==nil and type(facts.quality)=='number' then fields.quality=facts.quality end
   if type(facts.itemLevel)=='number' then fields.ilvl=facts.itemLevel end
   if type(facts.itemType)=='string' then fields.type=facts.itemType:lower() end
   if type(facts.itemSubType)=='string' then fields.subtype=facts.itemSubType:lower() end
   if type(facts.equipSlot)=='string' then
    local localized=_G[facts.equipSlot]
    fields.slot=facts.equipSlot:lower()..' '..(type(localized)=='string' and localized:lower() or '')
   end
   if type(facts.classID)=='number' then fields.classID=facts.classID end
   if type(facts.subclassID)=='number' then fields.subclassID=facts.subclassID end
   if type(facts.bindType)=='number' then fields.bindType=facts.bindType end
   if type(facts.isCraftingReagent)=='boolean' then fields.crafting=facts.isCraftingReagent end
   if type(facts.expansionID)=='number' then
    local expansion=_G['EXPANSION_NAME'..facts.expansionID]
    if type(expansion)=='string' and not secret(expansion) then fields.expansion=expansion:lower() end
   end
  end
 end
 return fields
end

local function isPoorQuality(item)
 local quality=item.quality
 if secret(quality) then return nil end
 if type(quality)~='number' then
  local facts=ns.ItemClassification and ns.ItemClassification:GetItemFacts(item) or nil
  quality=facts and facts.quality or nil
 end
 if not secret(quality) and type(quality)=='number' then return quality==0 end
 return nil
end

function C:AllItemsGroupKey(item,grouping)
 if grouping=='Quality' and (secret(item.quality) or type(item.quality)~='number') then
  return 'Unknown'
 end
 if grouping=='Item Level' then
  local fields=itemFields(item)
  local level=fields.ilvl
  if type(item.link)=='string' and not secret(item.link)
   and C_Item and type(C_Item.GetDetailedItemLevelInfo)=='function' then
   local ok,value=pcall(C_Item.GetDetailedItemLevelInfo,item.link)
   if ok and type(value)=='number' and not secret(value) and value>0 then level=value end
  end
  return level and ('Item Level '..level) or 'Unknown'
 end
 local key=self:GroupKey(item,nil,grouping)
 if grouping=='Expansion' and (not key or key=='Unknown') then return 'Legacy / Unknown' end
 return key or 'Unknown'
end

function C:CompileIndicators(options)
 local cache={}
 return function(item)
  local id=item.id
  if secret(id) or type(id)~='number' then return nil,{},{} end
  local key=not secret(item.link) and type(item.link)=='string' and item.link~='' and item.link or id
  local fields=cache[key]
  if not fields then
   fields=itemFields(item)
   if options.indicatorItemLevel and fields.slot and type(key)=='string'
    and C_Item and type(C_Item.GetDetailedItemLevelInfo)=='function' then
    local ok,level=pcall(C_Item.GetDetailedItemLevelInfo,key)
    if ok and not secret(level) and type(level)=='number' and level>0 then fields.actualLevel=level end
   end
   cache[key]=fields
  end
  local flags,details={},{}
  local function add(enabled,condition,flag,description)
   if enabled and condition then flags[#flags+1]=flag;details[#details+1]=description end
  end
  local binds=Enum and Enum.ItemBind or {}
  local classes=Enum and Enum.ItemClass or {}
  add(options.indicatorBoe,type(binds.OnEquip)=='number' and fields.bindType==binds.OnEquip,'E','Bind on Equip')
  add(options.indicatorBoa,
   (type(binds.ToWoWAccount)=='number' and fields.bindType==binds.ToWoWAccount)
    or (type(binds.ToBnetAccount)=='number' and fields.bindType==binds.ToBnetAccount),'A','Bind on Account')
  add(options.indicatorWarbound,
   (not secret(item.warbound) and item.warbound==true)
    or (type(binds.ToBnetAccountUntilEquipped)=='number' and fields.bindType==binds.ToBnetAccountUntilEquipped),
   'W','Warbound')
  add(options.indicatorQuest,
   (not secret(item.questItem) and item.questItem==true)
    or (type(classes.Questitem)=='number' and fields.classID==classes.Questitem),'Q','Quest item')
  add(options.indicatorJunk,not secret(item.quality) and item.quality==0,'J','Poor quality')
  return fields.actualLevel,flags,details
 end
end

local compare,termMatches
local function searchTerm(raw)
 local term=raw:gsub('^%s+',''):gsub('%s+$','')
 local field,op,value=term:match('^(%a+)%s*([<>=]+)%s*(.-)%s*$')
 if field=='itemlevel' then field='ilvl' end
 if field=='quality' or field=='ilvl' or field=='id' then
  local number=tonumber(value) or (field=='quality' and QUALITY_NAMES[value])
  if number and (op=='=' or op=='>' or op=='<' or op=='>=' or op=='<=') then
   return {field=field,op=op,value=number}
  end
 elseif field=='expansion' and op=='=' and value~='' then
  return {field='expansion',value=value}
 end
 local prefix,rest=term:match('^(%a+):%s*(.+)$')
 if prefix=='itemlevel' then prefix='ilvl' end
 if prefix=='binding' or prefix=='bind' then
  if rest=='boe' or rest=='boa' or rest=='warbound' then return {field=rest} end
 end
 if prefix and (FIELDS[prefix] or prefix=='expansion' or prefix=='id') then
  if prefix=='id' then
   local number=tonumber(rest)
   if number then return {field='id',op='=',value=number} end
  else return {field=prefix,value=rest} end
 end
 if term=='junk' or term=='consumable' or term=='reagent' or term=='quest'
  or term=='boe' or term=='boa' or term=='warbound' then
  return {field=term}
 end
 return {field='any',value=term}
end
function C:CompileSearch(query,strict)
 local raw=type(query)=='string' and query:lower():gsub('^%s+',''):gsub('%s+$','') or ''
 if raw=='' then
  if strict then return nil,'Enter a search after search:.' end
  return function() return true end
 end
 local groups,group,words,negate={},{},{},false
 local function finishTerm()
  if #words==0 then return false,'Expected a search term.' end
  local text=table.concat(words,' ')
  local term=searchTerm(text)
  if strict and term.field=='any' and text:find('[:<>=]') then
   return false,'Invalid search term: '..text
  end
  group[#group+1]={term=term,negate=negate}
  words={};negate=false
  return true
 end
 for word in raw:gmatch('%S+') do
  if word=='and' then
   local ok,err=finishTerm()
   if strict and not ok then return nil,err end
  elseif word=='or' then
   local ok,err=finishTerm()
   if strict and not ok then return nil,err end
   if #group>0 then groups[#groups+1]=group;group={} end
  elseif word=='not' and #words==0 then negate=not negate
  elseif word=='not' and strict then return nil,'Use AND NOT between search terms.'
  else words[#words+1]=word end
 end
 local ok,err=finishTerm()
 if strict and not ok then return nil,err end
 if #group>0 then groups[#groups+1]=group end
 local needItemLevel,hasJunkTerm=false,false
 for _,terms in ipairs(groups) do
  for _,entry in ipairs(terms) do
   if entry.term.field=='ilvl' then needItemLevel=true end
   if entry.term.field=='junk' then hasJunkTerm=true end
  end
 end
 local cache={}
 return function(item)
  if type(item)~='table' then return false end
  local name=item.name
  if not strict and not hasJunkTerm and type(name)=='string' and not secret(name)
   and name:lower():find(raw,1,true) then return true end
  local id=item.id
  local key=not secret(item.link) and type(item.link)=='string' and item.link~='' and item.link or nil
  if not key and type(id)=='number' and not secret(id) then
   local quality=not secret(item.quality) and type(item.quality)=='number' and item.quality or ''
   local itemName=not secret(name) and type(name)=='string' and name or ''
   key=tostring(id)..'\031'..tostring(quality)..'\031'..itemName
  end
  local fields=key and cache[key]
  if not fields then
   fields=itemFields(item)
   if needItemLevel then
    fields.ilvl=nil
    -- An item ID alone cannot distinguish the level of different item variants.
    if not secret(item.link) and type(item.link)=='string' and item.link~=''
     and C_Item and type(C_Item.GetDetailedItemLevelInfo)=='function' then
     local ok,actual=pcall(C_Item.GetDetailedItemLevelInfo,item.link)
     if ok and type(actual)=='number' and not secret(actual) then fields.ilvl=actual end
    end
   end
   if key then cache[key]=fields end
  end
  for _,terms in ipairs(groups) do
   local matches=true
   for _,entry in ipairs(terms) do
    local term=entry.term
    local result
    if term.field=='id' then
     if type(id)=='number' and not secret(id) then result=compare(term.op,id,term.value) end
    elseif term.field=='junk' then
     result=isPoorQuality(item)
    elseif term.field=='consumable' or term.field=='quest' then
     local classes=Enum and Enum.ItemClass
     local expected=classes and classes[term.field=='quest' and 'Questitem' or 'Consumable']
     if term.field=='quest' and not secret(item.questItem) and item.questItem==true then result=true
     elseif fields.classID~=nil and type(expected)=='number' then
      if term.field~='quest' or fields.classID==expected
       or (not secret(item.questItem) and item.questItem==false) then
       result=fields.classID==expected
      end
     end
    elseif term.field=='reagent' then result=fields.crafting
    elseif term.field=='boe' or term.field=='boa' or term.field=='warbound' then
     local bind=Enum and Enum.ItemBind
     if fields.bindType~=nil and type(bind)=='table' then
      if term.field=='boe' and type(bind.OnEquip)=='number' then result=fields.bindType==bind.OnEquip
      elseif term.field=='warbound' and type(bind.ToBnetAccountUntilEquipped)=='number' then
       result=fields.bindType==bind.ToBnetAccountUntilEquipped
      elseif term.field=='boa' and type(bind.ToWoWAccount)=='number' and type(bind.ToBnetAccount)=='number' then
       result=fields.bindType==bind.ToWoWAccount or fields.bindType==bind.ToBnetAccount
      end
     end
    elseif term.field=='ilvl' or term.field=='quality' then
     local actual=fields[term.field]
     if term.field=='quality' then
      if secret(item.quality) then actual=nil
      elseif type(item.quality)=='number' then actual=item.quality end
     end
     if actual~=nil then result=compare(term.op,actual,term.value) end
    elseif term.field=='any' then
     if term.value:match('^%d+$') and type(id)=='number' and not secret(id)
      and tostring(id):find(term.value,1,true) then result=true
     elseif termMatches(term,fields) then result=true
     elseif fields.name and fields.type and fields.subtype then result=false end
    else
     local actual=fields[term.field]
     if actual~=nil then result=actual:find(term.value,1,true)~=nil end
    end
    if result==nil or (entry.negate and result) or (not entry.negate and not result) then
     matches=false;break
    end
   end
   if matches then return true end
  end
  return false
 end
end
function C:ShowSearchHelp(owner)
 if not GameTooltip then return end
 GameTooltip:SetOwner(owner,'ANCHOR_RIGHT')
 GameTooltip:AddLine('Inventory Search')
 GameTooltip:AddLine('Name, ID, type, subtype or slot. Combine terms with AND, OR and NOT.',1,1,1,true)
 GameTooltip:AddLine('Examples: armor AND boe; itemlevel > 200; quality = epic; expansion = dragonflight',1,1,1,true)
 GameTooltip:AddLine('Fields: name:, type:, subtype:, slot:, id:, binding:. Keywords: junk, consumable, reagent, quest, boe, boa, warbound.',1,1,1,true)
 GameTooltip:AddLine('Binding searches describe item bind type, not current trade eligibility.',1,1,1,true)
 GameTooltip:AddLine('Unavailable item data cannot match metadata filters.',1,.7,.3,true)
 GameTooltip:Show()
end
compare=function(op,actual,expected)
 if op=='=' then return actual==expected end
 if op=='>' then return actual>expected end
 if op=='<' then return actual<expected end
 if op=='>=' then return actual>=expected end
 if op=='<=' then return actual<=expected end
 return false
end
termMatches=function(term,fields)
 if term.field=='ilvl' or term.field=='quality' then
  local actual=fields[term.field]
  return actual~=nil and compare(term.op,actual,term.value)
 end
 if term.field=='any' then
  return (fields.name and fields.name:find(term.value,1,true)~=nil)
   or (fields.type and fields.type:find(term.value,1,true)~=nil)
   or (fields.subtype and fields.subtype:find(term.value,1,true)~=nil)
   or false
 end
 local actual=fields[term.field]
 return actual~=nil and actual:find(term.value,1,true)~=nil
end
local function ruleMatches(terms,fields)
 for _,term in ipairs(terms) do
  if termMatches(term,fields) then return true end
 end
 return false
end

-- ===== classification =====
function C:BuildContext()
 local cfg=self:GetCategoryConfig()
 local ctx={cfg=cfg,rules={},names={}}
 for _,name in ipairs(C.builtinOrder) do ctx.names[name]=true end
 for alias in pairs(C.legacyAliases or {}) do ctx.names[alias]=true end
 for index,def in ipairs(cfg.custom) do
  ctx.names[def.name]=true
  local query=searchRule(def.rule)
  local match=query~=nil and self:CompileSearch(query,true) or nil
  local terms=query==nil and parseRule(def.rule) or nil
  if match or (terms and #terms>0) then
   ctx.rules[#ctx.rules+1]={name=def.name,terms=terms,match=match,
    priority=tonumber(def.priority) or 0,index=index}
  end
 end
 table.sort(ctx.rules,function(a,b)
  if a.priority~=b.priority then return a.priority>b.priority end
  return a.index<b.index
 end)
 return ctx
end
local function classifyWith(ctx,item)
 if not item then return 'Unclassified' end
 local id=item.id
 if type(id)=='number' and not secret(id) then
  local assigned=ctx.cfg.assignments[id]
  if assigned and ctx.names[assigned] then
   local category=C.legacyAliases and C.legacyAliases[assigned] or assigned
   if category~='Junk' or isPoorQuality(item)==true then return category end
  end
 end
 if #ctx.rules>0 then
  local fields=itemFields(item)
  for _,rule in ipairs(ctx.rules) do
   if (rule.name~='Junk' or isPoorQuality(item)==true)
    and (rule.match and rule.match(item) or rule.terms and ruleMatches(rule.terms,fields)) then
    return rule.name
   end
  end
 end
 return builtinClassify(C,item)
end
function C:Classify(item)
 return classifyWith(self:BuildContext(),item)
end

local function sortKey(item,mode)
 if mode=='name' then
  local name=type(item.name)=='string' and not secret(item.name) and item.name:lower() or ''
  return name
 elseif mode=='quality' then
  return (type(item.quality)=='number' and not secret(item.quality)) and item.quality or 0
 elseif mode=='count' then
  return (type(item.count)=='number' and not secret(item.count)) and item.count or 1
 elseif mode=='ilvl' then
  return itemFields(item).ilvl or 0
 end
 return 0
end
function C:SortItems(list,mode)
 if mode=='default' or not SORT_VALID[mode] or #list<2 then return list end
 local decorated={}
 for index,item in ipairs(list) do decorated[index]={item=item,index=index,key=sortKey(item,mode)} end
 local descending=mode~='name'
 table.sort(decorated,function(a,b)
  if a.key~=b.key then
   if descending then return a.key>b.key end
   return a.key<b.key
  end
  return a.index<b.index
 end)
 for index,entry in ipairs(decorated) do list[index]=entry.item end
 return list
end

-- Returns groups keyed by category name (hidden categories fold into Other).
function C:Group(items)
 local ctx=self:BuildContext()
 local groups={}
 for _,name in ipairs(self:GetAllNames()) do groups[name]={} end
 groups.Miscellaneous=groups.Miscellaneous or {}
 for _,item in ipairs(items) do
  local category=classifyWith(ctx,item)
  if not groups[category] or self:IsHidden(category) then
   category='Miscellaneous'
  end
  table.insert(groups[category],item)
 end
 for name,list in pairs(groups) do self:SortItems(list,self:GetSortMode(name)) end
 return groups
end

-- ===== editing (all writes go through the shared profile guard) =====
local function removeValue(list,value)
 for index=#list,1,-1 do if list[index]==value then table.remove(list,index) end end
end
local function dropReferences(store,profile,cfg,name)
 for id,category in pairs(store.assignments) do if category==name then store.assignments[id]=nil end end
 removeValue(store.order,name)
 store.pinned[name]=nil;store.hidden[name]=nil;store.collapsed[name]=nil;store.sort[name]=nil
 if type(cfg.profileGroups)=='table' and type(cfg.profileGroups[profile])=='table' then
  cfg.profileGroups[profile][name]=nil
 end
end
function C:CreateCategory(name,rule)
 local clean,err=validateName(name)
 if not clean then return false,err end
 if rule~=nil and rule~='' then
  local ok,message=self:ValidateRule(rule)
  if not ok then return false,message end
 end
 return mutate(function(store)
  if #store.custom>=MAX_CUSTOM then return false,'Custom category limit reached ('..MAX_CUSTOM..').' end
  store.custom[#store.custom+1]={name=clean,rule=rule or '',priority=0}
  store.order[#store.order+1]=clean
 end)
end
function C:RenameCategory(old,new)
 if not self:IsCustom(old) then return false,'Only custom categories can be renamed.' end
 local clean,err=validateName(new,old)
 if not clean then return false,err end
 if clean==old then return true end
 return mutate(function(store,profile,cfg)
  for _,def in ipairs(store.custom) do if def.name==old then def.name=clean end end
  -- A colliding built-in keeps its own assignments and presentation state.
  if not isBuiltin(old) then
   for id,category in pairs(store.assignments) do if category==old then store.assignments[id]=clean end end
   for index,name in ipairs(store.order) do if name==old then store.order[index]=clean end end
   for _,field in ipairs({'pinned','hidden','collapsed','sort'}) do
    if store[field][old]~=nil then store[field][clean]=store[field][old];store[field][old]=nil end
   end
   local groups=type(cfg.profileGroups)=='table' and cfg.profileGroups[profile]
   if type(groups)=='table' and groups[old]~=nil then groups[clean]=groups[old];groups[old]=nil end
  end
 end)
end
-- Deleting a custom category only removes presentation rules; its items fall back to
-- built-in classification, so nothing is lost or moved.
function C:DeleteCategory(name)
 if not self:IsCustom(name) then return false,'Built-in categories cannot be deleted; hide them instead.' end
 return mutate(function(store,profile,cfg)
  for index=#store.custom,1,-1 do if store.custom[index].name==name then table.remove(store.custom,index) end end
  -- Do not drop shared state while the built-in category still exists.
  if not isBuiltin(name) then dropReferences(store,profile,cfg,name) end
 end)
end
function C:SetRule(name,rule)
 if not self:IsCustom(name) then return false,'Only custom categories have search rules.' end
 if rule~='' then
  local ok,message=self:ValidateRule(rule)
  if not ok then return false,message end
 end
 return mutate(function(store)
  for _,def in ipairs(store.custom) do if def.name==name then def.rule=rule end end
 end)
end
function C:SetPriority(name,value)
 if not self:IsCustom(name) then return false,'Only custom categories have a priority.' end
 value=math.max(-99,math.min(99,math.floor((tonumber(value) or 0)+.5)))
 return mutate(function(store)
  for _,def in ipairs(store.custom) do if def.name==name then def.priority=value end end
 end)
end
function C:SetPinned(name,value)
 if not self:CategoryExists(name) then return false,'Unknown category.' end
 return mutate(function(store)
  clearLegacySettings(store.pinned,name)
  store.pinned[name]=value==true or nil
 end)
end
function C:SetHidden(name,value)
 if not self:CategoryExists(name) then return false,'Unknown category.' end
 if name=='Other' or name=='Miscellaneous' or name=='Unclassified' then
  return false,'Miscellaneous and Unclassified always stay visible so every item has a home.'
 end
 return mutate(function(store)
  clearLegacySettings(store.hidden,name)
  store.hidden[name]=value==true or nil
 end)
end
function C:SetSortMode(name,mode)
 if not self:CategoryExists(name) then return false,'Unknown category.' end
 if not SORT_VALID[mode] then return false,'Unknown sort mode.' end
 return mutate(function(store)
  clearLegacySettings(store.sort,name)
  store.sort[name]=mode~='default' and mode or nil
 end)
end
function C:MoveCategory(name,delta)
 if not self:CategoryExists(name) then return false,'Unknown category.' end
 return mutate(function(store)
  local list=baseOrder(store)
  for index,existing in ipairs(list) do
   if existing==name then
    local target=index+(delta<0 and -1 or 1)
    if target<1 or target>#list then return false,'Already at the end of the list.' end
    list[index],list[target]=list[target],list[index]
    break
   end
  end
  store.order=list
 end)
end
function C:AssignItem(itemID,name)
 if type(itemID)~='number' or itemID<1 or itemID~=math.floor(itemID) then return false,'Invalid item.' end
 if not self:CategoryExists(name) then return false,'Unknown category.' end
 return mutate(function(store)
  local count=0
  for _ in pairs(store.assignments) do count=count+1 end
  if store.assignments[itemID]==nil and count>=MAX_ASSIGNMENTS then return false,'Manual assignment limit reached.' end
  store.assignments[itemID]=name
 end)
end
function C:UnassignItem(itemID)
 if self:GetCategoryConfig().assignments[itemID]==nil then return false,'That item has no manual assignment.' end
 return mutate(function(store) store.assignments[itemID]=nil end)
end
function C:GetAssignments(name)
 local list={}
 for id,category in pairs(self:GetCategoryConfig().assignments) do
  if category==name then list[#list+1]=id end
 end
 table.sort(list)
 return list
end
function C:ResetCategories()
 return mutate(function(store,profile,cfg)
  cfg.profileCategories[profile]=newStore()
  if type(cfg.profileGroups)=='table' then cfg.profileGroups[profile]={} end
  self:DiscardPreview()
 end)
end

-- ===== preview =====
-- Reports how the active configuration would classify a set of items.
function C:PreviewCategory(name,items,limit)
 local ctx=self:BuildContext()
 local count,samples=0,{}
 for _,item in ipairs(items or {}) do
  local category=classifyWith(ctx,item)
  if self:IsHidden(category) then category='Miscellaneous' end
  if category==name then
   count=count+1
   if #samples<(limit or 5) and type(item.name)=='string' and not secret(item.name) then samples[#samples+1]=item.name end
  end
 end
 return count,samples
end
function C:PreviewRule(rule,items,limit)
 local query=searchRule(rule)
 local match=query~=nil and self:CompileSearch(query,true) or nil
 local terms=query==nil and parseRule(rule) or nil
 if not match and (not terms or #terms==0) then return 0,{} end
 local count,samples=0,{}
 for _,item in ipairs(items or {}) do
  if match and match(item) or terms and ruleMatches(terms,itemFields(item)) then
   count=count+1
   if #samples<(limit or 5) and type(item.name)=='string' and not secret(item.name) then samples[#samples+1]=item.name end
  end
 end
 return count,samples
end

-- ===== import / export / presets =====
function C:ExportConfig()
 local cfg=self:GetCategoryConfig()
 local lines={EXPORT_HEADER}
 for _,def in ipairs(cfg.custom) do
  lines[#lines+1]=table.concat({'C',def.name,def.rule or '',tostring(tonumber(def.priority) or 0)},'\t')
 end
 local ids={}
 for id in pairs(cfg.assignments) do ids[#ids+1]=id end
 table.sort(ids)
 for _,id in ipairs(ids) do lines[#lines+1]=table.concat({'A',tostring(id),cfg.assignments[id]},'\t') end
 for _,name in ipairs(cfg.order) do lines[#lines+1]='O\t'..name end
 for _,field in ipairs({{'P','pinned'},{'H','hidden'},{'Z','collapsed'}}) do
  local names={}
  for name in pairs(cfg[field[2]]) do names[#names+1]=name end
  table.sort(names)
  for _,name in ipairs(names) do lines[#lines+1]=field[1]..'\t'..name end
 end
 local names={}
 for name in pairs(cfg.sort) do names[#names+1]=name end
 table.sort(names)
 for _,name in ipairs(names) do lines[#lines+1]='S\t'..name..'\t'..cfg.sort[name] end
 return table.concat(lines,'\n')
end
-- Pure parser: validates everything before anything is written.
local function parseExport(str)
 if type(str)~='string' or #str>MAX_IMPORT then return nil,'Import text is missing or too large.' end
 local store=newStore()
 local first=true
 local known={}
 for _,name in ipairs(C.builtinOrder) do known[name]=true end
 local reservedAliases={}
 for name in pairs(C.legacyAliases or {}) do
  known[name]=true
  reservedAliases[name:lower()]=true
 end
 local customNames={}
 local lineNumber=0
 local deferred={}
 for line in (str:gsub('\r','')..'\n'):gmatch('(.-)\n') do
  lineNumber=lineNumber+1
  if line~='' then
   if first then
    if line~=EXPORT_HEADER then return nil,'Not an Armory category export (missing '..EXPORT_HEADER..').' end
    first=false
   else
    local kind,a,b,c=line:match('^(%a)\t([^\t]*)\t?([^\t]*)\t?([^\t]*)$')
    if kind=='C' then
     if #store.custom>=MAX_CUSTOM then return nil,'Too many custom categories.' end
     local name=a
     if name=='' or #name>MAX_NAME or name:find('[%c|]')
      or reservedAliases[name:lower()] or customNames[name:lower()] then
      return nil,'Line '..lineNumber..': invalid or duplicate category name.'
     end
     customNames[name:lower()]=true
     if b~='' then
      local ok,message=C:ValidateRule(b)
      if not ok then return nil,'Line '..lineNumber..': '..tostring(message) end
     end
     if c~='' and (not tonumber(c) or tonumber(c)%1~=0) then
      return nil,'Line '..lineNumber..': invalid priority.'
     end
     known[name]=true
     store.custom[#store.custom+1]={name=name,rule=b,priority=math.max(-99,math.min(99,math.floor(tonumber(c) or 0)))}
    elseif kind=='A' or kind=='O' or kind=='P' or kind=='H' or kind=='Z' or kind=='S' then
     deferred[#deferred+1]={kind=kind,a=a,b=b,line=lineNumber}
    else
     return nil,'Line '..lineNumber..': unrecognized entry.'
    end
   end
  end
 end
 if first then return nil,'The import text is empty.' end
 local assignmentCount=0
 for _,entry in ipairs(deferred) do
  if entry.kind=='A' then
   local id=tonumber(entry.a)
   if not id or id<1 or id~=math.floor(id) or not known[entry.b] then return nil,'Line '..entry.line..': invalid item assignment.' end
   assignmentCount=assignmentCount+1
   if assignmentCount>MAX_ASSIGNMENTS then return nil,'Too many manual assignments.' end
   store.assignments[id]=entry.b
  elseif entry.kind=='O' then
   if not known[entry.a] then return nil,'Line '..entry.line..': unknown category.' end
   store.order[#store.order+1]=entry.a
  elseif entry.kind=='P' then
   if not known[entry.a] then return nil,'Line '..entry.line..': unknown category.' end
   store.pinned[entry.a]=true
  elseif entry.kind=='H' then
   if not known[entry.a] or entry.a=='Other' or entry.a=='Miscellaneous' or entry.a=='Unclassified' then
    return nil,'Line '..entry.line..': invalid hidden category.'
   end
   store.hidden[entry.a]=true
  elseif entry.kind=='Z' then
   if not known[entry.a] then return nil,'Line '..entry.line..': unknown category.' end
   store.collapsed[entry.a]=true
  elseif entry.kind=='S' then
   if not known[entry.a] or not SORT_VALID[entry.b] or entry.b=='default' then
    return nil,'Line '..entry.line..': invalid category sort.'
   end
   store.sort[entry.a]=entry.b
  end
 end
 return store
end
local function importSummary(parsed)
 local existing={}
 for _,name in ipairs(C:GetAllNames()) do existing[name:lower()]=true end
 local collisions,names={},{}
 for _,def in ipairs(parsed.custom) do
  if #names<5 then names[#names+1]=def.name end
  if existing[def.name:lower()] then collisions[#collisions+1]=def.name end
 end
 local assignments,assignmentConflicts=0,0
 local current=C:GetCategoryConfig().assignments
 for id,name in pairs(parsed.assignments) do
  assignments=assignments+1
  if current[id]~=nil and current[id]~=name then assignmentConflicts=assignmentConflicts+1 end
 end
 return {categories=#parsed.custom,names=names,assignments=assignments,collisions=collisions,
  assignmentConflicts=assignmentConflicts}
end
function C:PreviewImport(str)
 local parsed,err=parseExport(str)
 if not parsed then return nil,err end
 return importSummary(parsed)
end
function C:ImportConfig(str,mode)
 local parsed,err=parseExport(str)
 if not parsed then return false,err end
 mode=mode or 'merge'
 if mode~='merge' and mode~='replace' then return false,'Unknown import mode.' end
 if mode=='merge' then
  local summary=importSummary(parsed)
  if #summary.collisions>0 then
   return false,'Duplicate category names: '..table.concat(summary.collisions,', ')..'. Rename them or explicitly replace the configuration.'
  end
  local current=self:GetCategoryConfig()
  if #current.custom+#parsed.custom>MAX_CUSTOM then return false,'Custom category limit reached ('..MAX_CUSTOM..').' end
  local count=0
  for _ in pairs(current.assignments) do count=count+1 end
  for id in pairs(parsed.assignments) do if current.assignments[id]==nil then count=count+1 end end
  if count>MAX_ASSIGNMENTS then return false,'Manual assignment limit reached.' end
  return mutate(function(store)
   for _,def in ipairs(parsed.custom) do store.custom[#store.custom+1]=def end
   for id,name in pairs(parsed.assignments) do
    if store.assignments[id]==nil then store.assignments[id]=name end
   end
   local imported={}
   for _,def in ipairs(parsed.custom) do imported[def.name]=true end
   for _,name in ipairs(parsed.order) do
    if imported[name] then store.order[#store.order+1]=name;imported[name]=nil end
   end
   for _,def in ipairs(parsed.custom) do
    local name=def.name
    for _,field in ipairs({'pinned','hidden','collapsed','sort'}) do
     store[field][name]=parsed[field][name]
    end
   end
  end)
 end
 return mutate(function(store,profile,cfg)
  cfg.profileCategories[profile]=parsed
  if type(cfg.profileGroups)=='table' and type(cfg.profileGroups[profile])=='table' then
   for name in pairs(cfg.profileGroups[profile]) do
    local known=isBuiltin(name)
    for _,def in ipairs(parsed.custom) do if def.name==name then known=true end end
    if not known then cfg.profileGroups[profile][name]=nil end
   end
  end
 end)
end
local function presets()
 local cfg=inventoryDB()
 if type(cfg.categoryPresets)~='table' then cfg.categoryPresets={} end
 return cfg.categoryPresets
end
function C:ListPresets()
 local cfg=ArmoryPrototypeDB and ArmoryPrototypeDB.inventoryUI
 local names={}
 if type(cfg)=='table' and type(cfg.categoryPresets)=='table' then
  for name,value in pairs(cfg.categoryPresets) do if type(value)=='string' then names[#names+1]=name end end
 end
 table.sort(names)
 return names
end
-- Presets are account-wide named exports; saving one never touches a profile.
function C:SavePreset(name)
 if type(name)~='string' then return false,'Enter a preset name.' end
 name=name:gsub('^%s+',''):gsub('%s+$','')
 if name=='' or #name>MAX_NAME or name:find('[%c|]') then return false,'Preset names must be 1-'..MAX_NAME..' characters.' end
 local store=presets()
 local count=0
 for _ in pairs(store) do count=count+1 end
 if store[name]==nil and count>=20 then return false,'Preset limit reached (20).' end
 store[name]=self:ExportConfig()
 return true
end
function C:LoadPreset(name)
 local cfg=ArmoryPrototypeDB and ArmoryPrototypeDB.inventoryUI
 local text=type(cfg)=='table' and type(cfg.categoryPresets)=='table' and cfg.categoryPresets[name]
 if type(text)~='string' then return false,'Preset not found.' end
 return self:ImportConfig(text,'replace')
end
function C:DeletePreset(name)
 local cfg=ArmoryPrototypeDB and ArmoryPrototypeDB.inventoryUI
 if type(cfg)~='table' or type(cfg.categoryPresets)~='table' or cfg.categoryPresets[name]==nil then
  return false,'Preset not found.'
 end
 cfg.categoryPresets[name]=nil
 return true
end

-- Callers must use C:GetOrder(); C.order remains the immutable built-in list.
