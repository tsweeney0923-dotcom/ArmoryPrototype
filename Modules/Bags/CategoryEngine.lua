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
local function isBuiltin(name)
 if C.legacyAliases and C.legacyAliases[name] then return true end
 for _,builtin in ipairs(C.builtinOrder) do if builtin==name then return true end end
 return false
end
local function newStore()
 return {custom={},assignments={},order={},pinned={},hidden={},collapsed={},sort={}}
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

function C:GetViewMode()
 local mode=inventoryDB().mode
 if mode=='unified' or mode=='triage' then return mode end
 return 'category'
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
-- Display order: pinned categories first, then the saved order. Miscellaneous is never
-- hidden so every item always has a visible home.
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
 return name~='Other' and name~='Miscellaneous'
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
function C:ValidateRule(rule)
 if type(rule)~='string' then return false,'Enter a rule.' end
 if #rule>MAX_RULE then return false,'Rules are limited to '..MAX_RULE..' characters.' end
 if rule:find('[%c|]') then return false,'Rules cannot contain control characters or |.' end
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
  local fn=(C_Item and C_Item.GetItemInfo) or GetItemInfo
  if type(fn)=='function' then
   local ok,infoName,_,infoQuality,level,_,class,subclass,_,equipLoc=pcall(fn,id)
   if ok then
    if not fields.name and type(infoName)=='string' and not secret(infoName) then fields.name=infoName:lower() end
    if fields.quality==nil and type(infoQuality)=='number' and not secret(infoQuality) then fields.quality=infoQuality end
    if type(level)=='number' and not secret(level) then fields.ilvl=level end
    if type(class)=='string' and not secret(class) then fields.type=class:lower() end
    if type(subclass)=='string' and not secret(subclass) then fields.subtype=subclass:lower() end
    if type(equipLoc)=='string' and not secret(equipLoc) and equipLoc~='' then
     local localized=_G[equipLoc]
     fields.slot=equipLoc:lower()..' '..(type(localized)=='string' and localized:lower() or '')
    end
   end
  end
 end
 return fields
end
local function compare(op,actual,expected)
 if op=='=' then return actual==expected end
 if op=='>' then return actual>expected end
 if op=='<' then return actual<expected end
 if op=='>=' then return actual>=expected end
 if op=='<=' then return actual<=expected end
 return false
end
local function termMatches(term,fields)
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
  local terms=parseRule(def.rule)
  if terms and #terms>0 then
   ctx.rules[#ctx.rules+1]={name=def.name,terms=terms,priority=tonumber(def.priority) or 0,index=index}
  end
 end
 table.sort(ctx.rules,function(a,b)
  if a.priority~=b.priority then return a.priority>b.priority end
  return a.index<b.index
 end)
 return ctx
end
local function classifyWith(ctx,item)
 if not item then return 'Miscellaneous' end
 local id=item.id
 if type(id)=='number' and not secret(id) then
  local assigned=ctx.cfg.assignments[id]
  if assigned and ctx.names[assigned] then
   return C.legacyAliases and C.legacyAliases[assigned] or assigned
  end
 end
 if #ctx.rules>0 then
  local fields=itemFields(item)
  for _,rule in ipairs(ctx.rules) do
   if ruleMatches(rule.terms,fields) then return rule.name end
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
 if name=='Other' or name=='Miscellaneous' then
  return false,'Miscellaneous always stays visible so every item has a home.'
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
 local terms=parseRule(rule)
 if not terms or #terms==0 then return 0,{} end
 local count,samples=0,{}
 for _,item in ipairs(items or {}) do
  if ruleMatches(terms,itemFields(item)) then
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
 for name in pairs(C.legacyAliases or {}) do known[name]=true end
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
      or (C.legacyAliases and C.legacyAliases[name]) or customNames[name] then
      return nil,'Line '..lineNumber..': invalid or duplicate category name.'
     end
     customNames[name]=true
     if b~='' then
      local ok,message=C:ValidateRule(b)
      if not ok then return nil,'Line '..lineNumber..': '..tostring(message) end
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
   if known[entry.a] then store.order[#store.order+1]=entry.a end
  elseif entry.kind=='P' then
   if known[entry.a] then store.pinned[entry.a]=true end
  elseif entry.kind=='H' then
   if known[entry.a] and entry.a~='Other' then store.hidden[entry.a]=true end
  elseif entry.kind=='Z' then
   if known[entry.a] then store.collapsed[entry.a]=true end
  elseif entry.kind=='S' then
   if known[entry.a] and SORT_VALID[entry.b] and entry.b~='default' then store.sort[entry.a]=entry.b end
  end
 end
 return store
end
function C:ImportConfig(str)
 local parsed,err=parseExport(str)
 if not parsed then return false,err end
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
 return self:ImportConfig(text)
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
