-- Armory Prototype: live global and per-module scaling.
-- Saved settings change only on Apply or Reset Page.
local addonName, ns = ...
ns.ScaleManager = ns.ScaleManager or {}
local manager = ns.ScaleManager
manager.minScale, manager.maxScale, manager.defaultScale = .5, 1.5, 1
manager.moduleIDs = {'CharacterSheet','Settings','ActionBars','UnitFrames','Bags',
 'QuestTracker','WorldMap','Minimap','Whispers','Tooltips','DeveloperTools','GearEvaluation'}
manager.frames = manager.frames or {}

local function Known(id)
 for _,v in ipairs(manager.moduleIDs) do if v==id then return true end end
 return false
end

local function Clamp(v)
 v=tonumber(v)
 if not v or v~=v or v==math.huge or v==-math.huge then return nil end
 return math.max(manager.minScale,math.min(manager.maxScale,v))
end

function manager:Initialize()
 ArmoryPrototypeDB=ArmoryPrototypeDB or {}
 local db=ArmoryPrototypeDB
 db.scales=db.scales or {}
 local s=db.scales
 if s.global==nil then s.global=1 end
 s.modules=s.modules or {}
 for _,id in ipairs(self.moduleIDs) do
  if s.modules[id]==nil then s.modules[id]=1 end
 end
 return s
end

function manager:GetGlobalScale()
 return Clamp(self:Initialize().global) or 1
end

function manager:GetModuleScale(id)
 if not Known(id) then return nil end
 return Clamp(self:Initialize().modules[id]) or 1
end

function manager:GetEffectiveScale(id)
 local m=self:GetModuleScale(id)
 return m and self:GetGlobalScale()*m or nil
end

function manager:GetModuleIDs()
 local t={}
 for i,id in ipairs(self.moduleIDs) do t[i]=id end
 return t
end

function manager:SetGlobalScale(value)
 value=Clamp(value)
 if not value then return false end
 self:Initialize().global=value
 self:RefreshFrames(false)
 return true
end

function manager:SetModuleScale(id,value)
 if not Known(id) then return false end
 value=Clamp(value)
 if not value then return false end
 self:Initialize().modules[id]=value
 self:RefreshFrames(false)
 return true
end

function manager:ResetGlobalScale() return self:SetGlobalScale(1) end
function manager:ResetModuleScale(id) return self:SetModuleScale(id,1) end

function manager:BeginPreview()
 local p={global=self:GetGlobalScale(),modules={}}
 for _,id in ipairs(self.moduleIDs) do p.modules[id]=self:GetModuleScale(id) end
 self.pending=p
 return p
end

function manager:GetPending() return self.pending or self:BeginPreview() end

function manager:GetPreviewEffectiveScale(id)
 if not Known(id) then return nil end
 local p=self:GetPending()
 return p.modules[id]
end

-- Adjusts global scale and synchronizes every module slider value to match
function manager:SetPreviewGlobal(v)
 v=Clamp(v)
 if not v then return false end
 local p=self:GetPending()
 local prevGlobal = p.global or 1
 local delta = v - prevGlobal
 p.global = v
 for _,id in ipairs(self.moduleIDs) do
  local cur = p.modules[id] or 1
  p.modules[id] = Clamp(cur + delta) or v
 end
 self:RefreshFrames(true)
 return true
end

function manager:SetPreviewModule(id,v)
 if not Known(id) then return false end
 v=Clamp(v)
 if not v then return false end
 self:GetPending().modules[id]=v
 self:RefreshFrames(true)
 return true
end

function manager:HasPendingChanges()
 if not self.pending then return false end
 if self.pending.global~=self:GetGlobalScale() then return true end
 for _,id in ipairs(self.moduleIDs) do
  if self.pending.modules[id]~=self:GetModuleScale(id) then return true end
 end
 return false
end

function manager:RegisterFrame(id,frame)
 if not Known(id) or not frame or type(frame.SetScale)~='function' then return false end
 self.frames[id]=frame
 self:ApplyFrame(id,self.pending~=nil)
 return true
end

function manager:ApplyFrame(id,preview)
 local frame=self.frames[id]
 if not frame then return end
 if type(InCombatLockdown)=='function' and InCombatLockdown() then
  self.needsCombatRefresh=true
  return
 end
 local scale=preview and self:GetPreviewEffectiveScale(id) or self:GetEffectiveScale(id)
 if scale then frame:SetScale(scale) end
end

function manager:RefreshFrames(preview)
 for id in pairs(self.frames) do self:ApplyFrame(id,preview) end
end

function manager:DiscardPreview()
 self.pending=nil
 self:RefreshFrames(false)
end

function manager:ResetPreview()
 local p=self:BeginPreview()
 self:RefreshFrames(true)
 return p
end

function manager:ApplyPending()
 if not self.pending then return false end
 local s=self:Initialize()
 s.global=self.pending.global
 for _,id in ipairs(self.moduleIDs) do s.modules[id]=self.pending.modules[id] end
 self.pending=nil
 self:RefreshFrames(false)
 return true
end

-- Reset Page: reset and SAVE immediately. Cancel must not undo it.
function manager:ResetAllToDefaults()
 local s=self:Initialize()
 s.global=1
 for _,id in ipairs(self.moduleIDs) do s.modules[id]=1 end
 self:BeginPreview()
 self:RefreshFrames(false)
 return true
end

-- Defer protected frame updates until combat ends, without polling.
local eventFrame=CreateFrame and CreateFrame('Frame')
if eventFrame then
 eventFrame:RegisterEvent('PLAYER_REGEN_ENABLED')
 eventFrame:SetScript('OnEvent',function()
  if manager.needsCombatRefresh then
   manager.needsCombatRefresh=nil
   manager:RefreshFrames(manager.pending~=nil)
  end
 end)
end
