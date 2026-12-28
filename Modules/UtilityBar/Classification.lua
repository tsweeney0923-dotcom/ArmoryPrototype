local _,ns=...
local data=assert(ns.UtilityClassificationData,'Utility Bar classification data must load first.')
local C={cache={},deferred={},version=data.version}
ns.UtilityClassification=C
local warned={}
local function warn(key,message)
 if not warned[key] then print('Armory Utility Bar: '..message);warned[key]=true end
end
local function plain(value)
 return not (type(issecretvalue)=='function' and issecretvalue(value))
end
local function current()
 if C.version~=data.version then
  C.cache={};C.deferred={};C.tooltipRules=nil;C.version=data.version
 end
end
function C:Invalidate(id)
 current()
 if id then self.cache[id]=nil;self.deferred[id]=nil;self.tooltipRules=nil
 else self.cache={};self.deferred={};self.tooltipRules=nil end
end
function C:HasDeferred() return next(self.deferred)~=nil end
function C:PruneDeferred(inventory)
 for id in pairs(self.deferred) do if not inventory[id] then self.deferred[id]=nil end end
end
function C:Get(id)
 current()
 local record=data.items[id]
 if record then return record.category,record.priority or 0,'item' end
 local cached=self.cache[id]
 if cached then return cached.category,cached.priority,cached.source end
 return 'UNKNOWN',0,'unknown'
end
function C:Includes(classification,category)
 local categories=data.categories[classification]
 if categories then
  for _,id in ipairs(categories) do if id==category then return true end end
 end
 return false
end
local function tooltipRules()
 if C.tooltipRules then return C.tooltipRules end
 local rules={}
 local complete=true
 if C_Spell and type(C_Spell.GetSpellDescription)=='function' then
  for id,category in pairs(data.spells) do
   local ok,text=pcall(C_Spell.GetSpellDescription,id)
   if not ok then warn('spell-description','Could not inspect a localized item spell description.')
   elseif plain(text) and type(text)=='string' and text~='' then
    if rules[text] and rules[text]~=category then rules[text]=false
    elseif rules[text]~=false then rules[text]=category end
   else complete=false
   end
   if not ok then complete=false end
  end
 else complete=false end
 if not complete then rules={} end
 C.tooltipRules=rules
 return rules
end
local function tooltipCategory(id,bag,slot)
 local lineType=Enum and Enum.TooltipDataLineType and Enum.TooltipDataLineType.ItemSpellTriggerOnUse
 if not lineType or not C_TooltipInfo or type(C_TooltipInfo.GetBagItem)~='function'
  or not C_Container or type(C_Container.GetContainerItemID)~='function'
  or type(bag)~='number' or type(slot)~='number' then return nil end
 local ok,currentID=pcall(C_Container.GetContainerItemID,bag,slot)
 if not ok then warn('tooltip-slot','Could not verify an item tooltip location.');return nil end
 if not plain(currentID) or currentID~=id then return nil end
 local good,tooltip=pcall(C_TooltipInfo.GetBagItem,bag,slot)
 if not good then warn('tooltip','Could not inspect an item tooltip.');return nil end
 if not plain(tooltip) or type(tooltip)~='table' or not plain(tooltip.lines) or type(tooltip.lines)~='table' then return nil end
 local rules=tooltipRules()
 for index=1,math.min(#tooltip.lines,40) do
  local line=tooltip.lines[index]
  if plain(line) and type(line)=='table' and plain(line.type) and line.type==lineType
   and plain(line.leftText) and type(line.leftText)=='string' then
   local text=line.leftText
   local category=rules[text]
   if not category and type(ITEM_SPELL_TRIGGER_ONUSE)=='string' then
    local prefix=ITEM_SPELL_TRIGGER_ONUSE..' '
    if text:sub(1,#prefix)==prefix then category=rules[text:sub(#prefix+1)] end
   end
   if category then return category end
  end
 end
end
function C:Classify(id,spell,bag,slot,outOfCombat)
 current()
 local category,priority,source=self:Get(id)
 if source~='unknown' or self.cache[id] then return category,priority,source end
 if plain(spell) and data.spells[spell] then
  category=data.spells[spell];source='spell'
 else
  local classID,subclassID
  if C_Item and type(C_Item.GetItemInfoInstant)=='function' then
   local ok,_,_,_,_,_,class,subclass=pcall(C_Item.GetItemInfoInstant,id)
   if not ok then warn('item-class','Could not inspect item classification metadata.')
   elseif plain(class) and plain(subclass) then classID,subclassID=class,subclass end
  end
  local classes=Enum and Enum.ItemClass
  local subclasses=Enum and Enum.ItemConsumableSubclass
  if classes and type(classID)=='number' and classID==classes.Questitem then category,source='QUEST','metadata'
  elseif classes and type(classID)=='number' and classID==classes.Consumable then
   if subclasses and type(subclassID)=='number' and subclassID==subclasses.Bandage then category,source='BANDAGE','metadata'
   elseif subclasses and type(subclassID)=='number' and (subclassID==subclasses.Elixir or subclassID==subclasses.Flasksphials) then
    category,source='BUFF','metadata'
   elseif outOfCombat then
    local result=tooltipCategory(id,bag,slot)
    if result then category,source=result,'tooltip' end
   else self.deferred[id]=true;return 'UNKNOWN',0,'unknown' end
  end
 end
 self.deferred[id]=nil
 self.cache[id]={category=category,priority=0,source=source}
 return category,0,source
end
