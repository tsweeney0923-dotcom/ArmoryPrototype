-- Armory Prototype: live tracked quest list, Blizzard objective tracker remains available.
local _,ns=...
ns.QuestTrackerLive=ns.QuestTrackerLive or {}
local Q=ns.QuestTrackerLive
local function settings()
 ArmoryPrototypeDB=ArmoryPrototypeDB or {}
 ArmoryPrototypeDB.questTrackerLive=ArmoryPrototypeDB.questTrackerLive or {enabled=true,width=300,showHeader=true}
 return ArmoryPrototypeDB.questTrackerLive
end
function Q:Build()
 if self.frame then return end
 local f=CreateFrame('Frame','ArmoryLiveQuestTracker',UIParent)
 f:SetSize(300,250);f:SetPoint('TOPRIGHT',UIParent,'TOPRIGHT',-55,-220)
 local bg=f:CreateTexture(nil,'BACKGROUND');bg:SetAllPoints();bg:SetColorTexture(.055,.065,.08,.86)
 local header=f:CreateFontString(nil,'OVERLAY','GameFontNormal');header:SetPoint('TOPLEFT',10,-10);header:SetText('TRACKED QUESTS')
 local lines={}
 for i=1,8 do local line=f:CreateFontString(nil,'OVERLAY','GameFontHighlightSmall');line:SetPoint('TOPLEFT',10,-20-i*23);line:SetWidth(280);line:SetJustifyH('LEFT');lines[i]=line end
 self.frame=f;self.lines=lines;self.header=header
 if ns.LayoutManager then ns.LayoutManager:Register('QuestTrackerLive',f) end
end
function Q:Refresh()
 self:Build()
 local s=settings()
 local active=s.enabled and (not ns.ModuleManager or ns.ModuleManager:IsEnabled('QuestTracker'))
 self.frame:SetShown(active)
 self.frame:SetWidth(s.width);self.header:SetShown(s.showHeader)
 if not active then return end
 local quests={}
 if C_QuestLog and C_QuestLog.GetNumQuestWatches and C_QuestLog.GetQuestIDForQuestWatchIndex then
  local n=C_QuestLog.GetNumQuestWatches() or 0
  for i=1,math.min(n,8) do
   local id=C_QuestLog.GetQuestIDForQuestWatchIndex(i)
   local title=id and C_QuestLog.GetTitleForQuestID and C_QuestLog.GetTitleForQuestID(id)
   if type(title)=='string' then quests[#quests+1]=title end
  end
 end
 for i,line in ipairs(self.lines) do line:SetText(quests[i] or (i==1 and #quests==0 and 'No tracked quests' or '')) end
end
function Q:SetOption(key,value)
 local s=settings()
 if key=='enabled' then s.enabled=value==true
 elseif key=='width' then s.width=math.max(200,math.min(450,tonumber(value) or s.width))
 elseif key=='showHeader' then s.showHeader=value==true
 else return false end
 self:Refresh();return true
end
function Q:GetSettings() return settings() end
local e=CreateFrame('Frame')
for _,v in ipairs({'PLAYER_ENTERING_WORLD','QUEST_LOG_UPDATE','QUEST_WATCH_LIST_CHANGED','ZONE_CHANGED_NEW_AREA'}) do e:RegisterEvent(v) end
e:SetScript('OnEvent',function() Q:Refresh() end)
