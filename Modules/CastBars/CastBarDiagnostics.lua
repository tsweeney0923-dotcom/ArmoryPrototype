-- Temporary, session-only cast bar diagnostics. Remove after Retail investigation.
local _,ns=...
local ENABLE_ON_LOAD=false
local D={enabled=false,entries={},sequence=0,context=nil}
ns.CastBarDiagnostics=D
_G.ArmoryCastBarDiagnostics=D

local function safe(value)
 if type(issecretvalue)~='function' then return '<unavailable>' end
 if issecretvalue(value) then return '<secret>' end
 local kind=type(value)
 if kind=='boolean' or kind=='number' then return value end
 if kind=='string' and #value<=64 and not value:find('[^%w_%.%-]') then return value end
 if value==nil then return '<none>' end
 return '<unavailable>'
end
local function read(frame,method)
 if not frame or type(frame[method])~='function' then return '<unavailable>' end
 local ok,value=pcall(frame[method],frame)
 if not ok then return '<read-error>' end
 return safe(value)
end
local function native(unit)
 if unit=='player' then return _G.PlayerCastingBarFrame end
 if unit=='target' then return _G.TargetFrameSpellBar end
 if unit=='focus' then return _G.FocusFrameSpellBar end
end
function D:Start()
 self.entries={}
 self.modes={}
 self.started=GetTime()
 self.context=nil
 self.generation=(self.generation or 0)+1
 self.pendingPost=0
 self.enabled=true
 self:Record('start')
end
function D:Stop()
 if self.enabled then self:Record('stop') end
 self.enabled=false
 self.context=nil
 self.generation=(self.generation or 0)+1
 self.pendingPost=0
end
function D:BeginEvent(event,unit)
 if not self.enabled then return end
 self.context={event=safe(event),unit=safe(unit)}
 self:Record('event')
end
function D:EndEvent()
 self.context=nil
end
function D:QueueAfterEvent()
 if not self.enabled then return end
 if not C_Timer or type(C_Timer.After)~='function' then
  self:Record('post-unavailable')
  return
 end
 if self.pendingPost>=20 then
  self:Record('post-dropped')
  return
 end
 local generation,context=self.generation,self.context
 self.pendingPost=self.pendingPost+1
 C_Timer.After(0,function()
  if not D.enabled or D.generation~=generation then return end
  D.pendingPost=D.pendingPost-1
  local previous=D.context
  D.context=context
  for _,unit in ipairs({'player','target','focus'}) do D:Record('post-event',unit) end
  D.context=previous
 end)
end
function D:Record(kind,unit,classification,skip,transition,result)
 if not self.enabled then return end
 local safeUnit=safe(unit)
 local safeKind=safe(kind)
 local safeClass=safe(classification)
 local safeSkip=safe(skip)
 if safeUnit=='player' or safeUnit=='target' or safeUnit=='focus' then
  if safeKind=='refresh' then
   if safeSkip=='disabled' then self.modes[safeUnit]='disabled'
   elseif safeSkip=='no-frame' then self.modes[safeUnit]='unavailable'
   elseif safeSkip=='interrupted-feedback' then self.modes[safeUnit]='feedback'
   elseif safeSkip=='stop-pending' then self.modes[safeUnit]='stopping'
   else self.modes[safeUnit]=safeClass end
  elseif safeKind=='sync-disabled' then self.modes[safeUnit]='disabled'
  elseif safeKind=='interrupted' then self.modes[safeUnit]='feedback'
  elseif safeKind=='finish-cast' then self.modes[safeUnit]='stopping'
  elseif safeKind=='end-cast' or safeKind=='feedback-ended' then self.modes[safeUnit]='idle' end
 end
 local m=ns.CastBars
 local bridge=m and m.BlizzardBridge
 local f=m and m.frames and m.frames[safeUnit]
 local b=native(safeUnit)
 local owned='<unavailable>'
 if bridge then
  if safeUnit=='player' then owned=safe(bridge.owned)
  elseif safeUnit=='target' or safeUnit=='focus' then
   owned=false
  end
 end
 local pending='<unavailable>'
 if self.getPending then pending=safe(self.getPending()) end
 local combatState='<unavailable>'
 if type(InCombatLockdown)=='function' then combatState=safe(InCombatLockdown()) end
 self.sequence=self.sequence+1
 local entry={
  sequence=self.sequence,time=GetTime()-self.started,
  kind=safeKind,event=self.context and self.context.event or '<none>',
  eventUnit=self.context and self.context.unit or '<none>',
  combat=combatState,unit=safeUnit,mode=self.modes[safeUnit] or '<unknown>',
  classification=safeClass,skip=safeSkip,
  customShown=read(f,'IsShown'),customAlpha=read(f,'GetAlpha'),
  nativeShown=read(b,'IsShown'),nativeAlpha=read(b,'GetAlpha'),
  transition=safe(transition),result=safe(result),owned=owned,
  pending=pending,
 }
 local entries=self.entries
 entries[#entries+1]=entry
 if #entries>300 then table.remove(entries,1) end
end
function D:Dump(first,count)
 first=safe(first)
 count=safe(count)
 if type(first)~='number' then first=1 end
 if type(count)~='number' then count=20 end
 first=math.max(1,math.floor(first))
 count=math.max(1,math.min(20,math.floor(count)))
 print('Armory cast diagnostics: '..#self.entries..' entries; showing '..first..'-'..math.min(#self.entries,first+count-1))
 for i=first,math.min(#self.entries,first+count-1) do
  local e=self.entries[i]
  print(('%d %.3f %s event=%s eventUnit=%s combat=%s unit=%s mode=%s read=%s skip=%s custom=%s/%s native=%s/%s transition=%s result=%s owned=%s pending=%s'):format(
   e.sequence,e.time,e.kind,e.event,e.eventUnit,tostring(e.combat),e.unit,e.mode,e.classification,e.skip,
   tostring(e.customShown),tostring(e.customAlpha),tostring(e.nativeShown),tostring(e.nativeAlpha),
   e.transition,tostring(e.result),tostring(e.owned),tostring(e.pending)))
 end
end
if ENABLE_ON_LOAD then D:Start() end
