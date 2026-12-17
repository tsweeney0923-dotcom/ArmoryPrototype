-- Armory Enhanced QoL: integrated dungeon, inventory and personalization features.
-- No slash commands and no independent ModuleManager entry.
local _, ns = ...
ns.EnhancedQoLPlus = ns.EnhancedQoLPlus or {}
local Q = ns.EnhancedQoLPlus
local function safe(v)
  if type(issecretvalue)=='function' and issecretvalue(v) then return nil end
  return v
end
local function number(v)
  v=safe(v)
  return type(v)=='number' and v==v and v~=math.huge and v~=-math.huge and v or nil
end
local defaults={combatHUD=false,cooldowns=true,interrupt=true,utility=false,inventoryWarning=true,
  newItemHighlight=true,recentLoot=true,equipmentSets=true,itemLevel=true,
  mythic=true,deathCounter=true,keystone=true,battleRes=true,objectives=true,partyUtility=true,
  combatVisibility=false,lowSpace=5,interruptSpellID=0,trackedSpells={},utilityItems={},
  layoutPreset='Custom',hudX=0,hudY=-155,historyLimit=30}
local layoutPresets={Custom=true,Dungeon=true,Raid=true,Solo=true,Minimal=true}
local function prefs()
  ArmoryPrototypeDB=ArmoryPrototypeDB or {}
  local db=ArmoryPrototypeDB
  db.enhancedQoLPlus=db.enhancedQoLPlus or {}
  local p=db.enhancedQoLPlus
  for k,v in pairs(defaults) do if p[k]==nil then p[k]=type(v)=='table' and {} or v end end
  return p
end
function Q:GetOptions() return prefs() end
function Q:SetOption(k,v)
  local default=defaults[k]
  if default==nil or type(default)~=type(v) or type(v)=='table' then return false end
  if type(v)=='number' then
    if not number(v) then return false end
    if (k=='lowSpace' and (v<0 or v>100 or v~=math.floor(v)))
      or (k=='interruptSpellID' and (v<0 or v>=100000000 or v~=math.floor(v)))
      or (k=='historyLimit' and (v<1 or v>100 or v~=math.floor(v))) then return false end
  elseif k=='layoutPreset' and not layoutPresets[v] then
    return false
  end
  local p=prefs()
  p[k]=v
  if k=='utility' then self:RebuildUtility() end
  if k=='layoutPreset' then self:ApplyPreset() end
  self:Refresh()
  return true
end
local function listFromText(text, max)
  local out,seen={},{}
  for token in tostring(text or ''):gmatch('%d+') do
    local id=tonumber(token)
    if id and id>0 and id<100000000 and not seen[id] and #out<(max or 12) then
      out[#out+1]=id;seen[id]=true
    end
  end
  return out
end
function Q:SetIDs(kind,text)
  if kind~='trackedSpells' and kind~='utilityItems' then return false end
  prefs()[kind]=listFromText(text,12)
  self:RebuildUtility()
  self:Refresh()
  return true
end
local hud, text, utilityFrame, buttons={},nil,nil,{}
local recent={}
local function createHUD()
  if hud.frame then return end
  local f=CreateFrame('Frame','ArmoryEnhancedDungeonHUD',UIParent,'BackdropTemplate')
  f:SetSize(510,150);f:SetPoint('TOP',UIParent,'TOP',prefs().hudX,prefs().hudY)
  f:SetBackdrop({bgFile='Interface\\Buttons\\WHITE8X8',edgeFile='Interface\\Tooltips\\UI-Tooltip-Border',edgeSize=12})
  f:SetBackdropColor(.045,.05,.07,.9);f:SetBackdropBorderColor(.55,.43,.24,.9)
  f:SetMovable(true);f:EnableMouse(true);f:RegisterForDrag('LeftButton')
  f:SetScript('OnDragStart',function(self) if not InCombatLockdown() then self:StartMoving() end end)
  f:SetScript('OnDragStop',function(self)
    self:StopMovingOrSizing()
    local x,y=self:GetCenter();local ux,uy=UIParent:GetCenter()
    if x and ux then prefs().hudX=math.floor(x-ux);prefs().hudY=math.floor(y-uy) end
  end)
  local t=f:CreateFontString(nil,'OVERLAY','GameFontHighlightSmall')
  t:SetPoint('TOPLEFT',12,-12);t:SetWidth(485);t:SetJustifyH('LEFT');t:SetJustifyV('TOP')
  hud.frame=f;text=t
  if ns.LayoutManager then ns.LayoutManager:Register('EnhancedDungeonHUD',f) end
end
local function getCooldown(id)
  if not C_Spell or type(C_Spell.GetSpellCooldown)~='function' then return nil end
  local ok,cd=pcall(C_Spell.GetSpellCooldown,id)
  if not ok or not cd or not safe(cd) then return nil end
  local start,duration=number(cd.startTime),number(cd.duration)
  if not start or not duration then return nil end
  if duration<=0 or start<=0 then return 0 end
  return math.max(0,math.ceil(start+duration-GetTime()))
end
local function nameOfSpell(id)
  if C_Spell and type(C_Spell.GetSpellInfo)=='function' then
    local ok,info=pcall(C_Spell.GetSpellInfo,id)
    if ok and info and safe(info) and safe(info.name) then return info.name end
  end
  return tostring(id)
end
local function cooldownLines()
  local p=prefs();if not p.cooldowns then return nil end
  local lines={}
  for _,id in ipairs(p.trackedSpells) do
    local cd=getCooldown(id)
    lines[#lines+1]=nameOfSpell(id)..': '..(cd and (cd==0 and 'Ready' or (cd..'s')) or 'Unavailable')
  end
  return #lines>0 and 'Cooldowns: '..table.concat(lines,' | ') or 'Cooldowns: configure spell IDs in Settings'
end
local function interruptLine()
  local p=prefs();if not p.interrupt then return nil end
  local id=number(p.interruptSpellID)
  if not id or id<=0 then return 'Interrupt: choose your spell ID in Settings' end
  local cd=getCooldown(id)
  return 'Interrupt ('..nameOfSpell(id)..'): '..(cd and (cd==0 and 'Ready' or (cd..'s')) or 'Unavailable')
end
local function challengeLine()
  local p=prefs();if not p.mythic then return nil end
  if not C_ChallengeMode or type(C_ChallengeMode.IsChallengeModeActive)~='function' then return 'Mythic+: unavailable' end
  local ok,active=pcall(C_ChallengeMode.IsChallengeModeActive)
  if not ok then return 'Mythic+: unavailable' end
  active=safe(active)
  if active == nil then return 'Mythic+: unavailable' end
  if active ~= true then return 'Mythic+: inactive' end
  local lines={'Mythic+: active'}
  if p.keystone then
    if type(C_ChallengeMode.GetActiveKeystoneInfo)=='function' then
      local yes,level=pcall(C_ChallengeMode.GetActiveKeystoneInfo)
      if yes and number(level) then lines[#lines+1]='Key +'..level
      else lines[#lines+1]='Key: unavailable' end
    else
      lines[#lines+1]='Key: unavailable'
    end
  end
  if p.deathCounter then
    if type(C_ChallengeMode.GetDeathCount)=='function' then
      local yes,deaths=pcall(C_ChallengeMode.GetDeathCount)
      if yes and number(deaths) then lines[#lines+1]='Deaths '..deaths
      else lines[#lines+1]='Deaths: unavailable' end
    else
      lines[#lines+1]='Deaths: unavailable'
    end
  end
  if type(C_ChallengeMode.GetStartTime)=='function' then
    local yes,start=pcall(C_ChallengeMode.GetStartTime)
    if yes and number(start) and start>0 then
      lines[#lines+1]='Elapsed '..math.floor(math.max(0,GetTime()-start))..'s'
    else
      lines[#lines+1]='Elapsed: unavailable'
    end
  else
    lines[#lines+1]='Elapsed: unavailable'
  end
  return table.concat(lines,' | ')
end
local function inventoryLine()
  local p=prefs();if not p.inventoryWarning then return nil end
  if not C_Container or type(C_Container.GetContainerNumFreeSlots)~='function' then return nil end
  local total=0
  for bag=0,5 do
    local ok,free=pcall(C_Container.GetContainerNumFreeSlots,bag)
    if ok and number(free) then total=total+free end
  end
  if total<=p.lowSpace then return '|cffffaa33Inventory low: '..total..' free slots|r' end
end
local function equipmentLine()
  if not prefs().equipmentSets or not C_EquipmentSet or type(C_EquipmentSet.GetEquipmentSetIDs)~='function' then return nil end
  local ok,ids=pcall(C_EquipmentSet.GetEquipmentSetIDs)
  if not ok or type(safe(ids))~='table' then return nil end
  local names={}
  for _,id in ipairs(ids) do
    local yes,name=pcall(C_EquipmentSet.GetEquipmentSetInfo,id)
    if yes and type(safe(name))=='string' then names[#names+1]=name end
  end
  return #names>0 and 'Equipment sets: '..table.concat(names,', ') or nil
end
local function objectiveLine()
  if not prefs().objectives then return nil end
  if C_Scenario and type(C_Scenario.GetInfo)=='function' then
    local ok,name,_,num=pcall(C_Scenario.GetInfo)
    if ok and type(safe(name))=='string' and name~='' then return 'Objective: '..name end
  end
  return nil
end
local function recentLine()
  if not prefs().recentLoot or #recent==0 then return nil end
  return 'Recent loot: '..tostring(recent[1]):sub(1,100)
end
local function partyLine()
  if not prefs().partyUtility then return nil end
  if type(IsInGroup)=='function' and IsInGroup() then
    local count=type(GetNumGroupMembers)=='function' and number(GetNumGroupMembers()) or nil
    return 'Group: '..(count and tostring(count)..' members' or 'active')..' | Party cooldowns: unverified'
  end
end
function Q:Refresh()
  if not hud.frame then return end
  local p=prefs()
  local lines={}
  for _,fn in ipairs({cooldownLines,interruptLine,challengeLine,inventoryLine,equipmentLine,objectiveLine,recentLine,partyLine}) do
    local ok,v=pcall(fn)
    if ok and type(v)=='string' then lines[#lines+1]=v end
  end
  text:SetText(table.concat(lines,'\n'))
  local combat=type(UnitAffectingCombat)=='function' and safe(UnitAffectingCombat('player')) == true
  hud.frame:SetShown(p.combatHUD and #lines>0 and (not p.combatVisibility or combat))
end
function Q:RebuildUtility()
  if not utilityFrame then return end
  if InCombatLockdown and InCombatLockdown() then self.pendingUtility=true;return end
  local p=prefs()
  for i,btn in ipairs(buttons) do
    local id=p.utilityItems[i]
    btn:SetAttribute('type',id and 'item' or nil)
    btn:SetAttribute('item',id and ('item:'..id) or nil)
    btn:SetShown(p.utility and id~=nil)
    if id and C_Item and type(C_Item.GetItemIconByID)=='function' then
      local ok,icon=pcall(C_Item.GetItemIconByID,id)
      btn.icon:SetTexture(ok and safe(icon) or 'Interface\\Icons\\INV_Misc_QuestionMark')
    end
  end
  utilityFrame:SetShown(p.utility and #p.utilityItems>0)
end
function Q:ApplyPreset()
  if not hud.frame or not utilityFrame then return end
  if InCombatLockdown and InCombatLockdown() then self.pendingPreset=true;return end
  local positions={Dungeon={0,-165},Raid={0,-125},Solo={260,-155},Minimal={0,-95}}
  local pos=positions[prefs().layoutPreset]
  if not pos then return end
  hud.frame:ClearAllPoints();hud.frame:SetPoint('TOP',UIParent,'TOP',pos[1],pos[2])
  utilityFrame:ClearAllPoints();utilityFrame:SetPoint('TOP',UIParent,'TOP',pos[1],pos[2]-155)
end
local function buildUtility()
  if utilityFrame then return end
  utilityFrame=CreateFrame('Frame','ArmoryEnhancedUtilityBar',UIParent)
  utilityFrame:SetSize(480,40);utilityFrame:SetPoint('TOP',UIParent,'TOP',0,-315)
  for i=1,12 do
    local b=CreateFrame('Button',nil,utilityFrame,'SecureActionButtonTemplate')
    b:SetSize(34,34);b:SetPoint('LEFT',utilityFrame,'LEFT',(i-1)*39,0)
    b:RegisterForClicks('AnyUp')
    local icon=b:CreateTexture(nil,'ARTWORK');icon:SetAllPoints();b.icon=icon
    b:SetNormalTexture('Interface\\Buttons\\UI-Quickslot2')
    buttons[i]=b
  end
  if ns.LayoutManager then ns.LayoutManager:Register('EnhancedUtilityBar',utilityFrame) end
  Q:RebuildUtility()
end
-- Bounded recent loot, with no attempt to treat bank transfers as loot.
function Q:GetRecentLoot()
  local copy={}
  for i=1,#recent do copy[i]=recent[i] end
  return copy
end
local events=CreateFrame('Frame')
for _,e in ipairs({'PLAYER_LOGIN','PLAYER_ENTERING_WORLD','PLAYER_REGEN_ENABLED','BAG_UPDATE_DELAYED',
  'SPELL_UPDATE_COOLDOWN','CHALLENGE_MODE_START','CHALLENGE_MODE_COMPLETED',
  'CHALLENGE_MODE_DEATH_COUNT_UPDATED','PLAYER_EQUIPMENT_CHANGED','ENCOUNTER_START','ENCOUNTER_END','CHAT_MSG_LOOT'}) do
  events:RegisterEvent(e)
end
events:SetScript('OnEvent',function(_,event,msg)
  if event=='PLAYER_LOGIN' then createHUD();buildUtility();Q:ApplyPreset() end
  if event=='PLAYER_REGEN_ENABLED' and Q.pendingUtility then Q.pendingUtility=nil;Q:RebuildUtility() end
  if event=='PLAYER_REGEN_ENABLED' and Q.pendingPreset then Q.pendingPreset=nil;Q:ApplyPreset() end
  if event=='CHAT_MSG_LOOT' and msg~=nil and prefs().recentLoot and type(safe(msg))=='string' then
    table.insert(recent,1,msg)
    while #recent>math.max(1,math.min(100,number(prefs().historyLimit) or 30)) do table.remove(recent) end
  end
  if Q.Refresh then Q:Refresh() end
end)

if C_Timer and type(C_Timer.NewTicker)=='function' then
  C_Timer.NewTicker(2,function() if hud.frame and prefs().combatHUD then Q:Refresh() end end)
end
