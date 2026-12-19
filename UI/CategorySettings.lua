-- Bags > Categories settings page. One shared category configuration per profile
-- drives Inventory, Character Bank, Warband Bank and cached Account Inventory.
local _,ns=...

local function parseItemID(text)
 if type(text)~='string' then return nil end
 text=text:gsub('^%s+',''):gsub('%s+$','')
 if text=='' then return nil end
 local id=text:match('item:(%d+)') or text:match('^(%d+)$')
 if id then return tonumber(id) end
 if C_Item and type(C_Item.GetItemInfoInstant)=='function' then
  local ok,itemID=pcall(C_Item.GetItemInfoInstant,text)
  if ok and type(itemID)=='number' then return itemID end
 end
 return nil
end

local function itemName(id)
 local fn=C_Item and C_Item.GetItemInfo or GetItemInfo
 if type(fn)=='function' then
  local ok,name=pcall(fn,id)
  if ok and type(name)=='string' and not (issecretvalue and issecretvalue(name)) then return name end
 end
 return 'item '..id
end

-- A single reusable dialog: line input, multi-line box, or plain confirmation.
local function ensureDialog(ctx)
 local frame=ctx.frame
 if frame.categoryDialog then return frame.categoryDialog end
 local dialog=CreateFrame('Frame',nil,frame)
 dialog:SetSize(560,330)
 dialog:SetPoint('CENTER',frame,'CENTER')
 dialog:SetFrameStrata('FULLSCREEN_DIALOG')
 dialog:SetFrameLevel(frame:GetFrameLevel()+50)
 dialog:EnableMouse(true)
 local bg=dialog:CreateTexture(nil,'BACKGROUND');bg:SetAllPoints();bg:SetColorTexture(.07,.08,.10,.99)
 ns.ApplyBorder(dialog,.86,.67,.32,1)
 dialog.title=ctx.Label(dialog,'',16);dialog.title:SetPoint('TOPLEFT',18,-16)
 dialog.message=ctx.Label(dialog,'',11,.78,.77,.70)
 dialog.message:SetPoint('TOPLEFT',22,-46);dialog.message:SetWidth(515);dialog.message:SetWordWrap(true);dialog.message:SetJustifyH('LEFT')
 local line=CreateFrame('EditBox',nil,dialog,'InputBoxTemplate')
 line:SetSize(500,28);line:SetPoint('TOPLEFT',28,-100);line:SetAutoFocus(false)
 local scrollFrame=CreateFrame('ScrollFrame',nil,dialog,'UIPanelScrollFrameTemplate')
 scrollFrame:SetPoint('TOPLEFT',22,-98);scrollFrame:SetPoint('BOTTOMRIGHT',-40,64)
 local box=CreateFrame('EditBox',nil,scrollFrame)
 box:SetMultiLine(true);box:SetAutoFocus(false);box:SetFontObject(ChatFontNormal or GameFontNormal)
 box:SetWidth(480);box:SetMaxLetters(60000)
 scrollFrame:SetScrollChild(box)
 local boxBg=dialog:CreateTexture(nil,'BACKGROUND',nil,1)
 boxBg:SetPoint('TOPLEFT',scrollFrame,-4,4);boxBg:SetPoint('BOTTOMRIGHT',scrollFrame,24,-4);boxBg:SetColorTexture(0,0,0,.45)
 dialog.feedback=ctx.Label(dialog,'',11,1,.5,.43)
 dialog.feedback:SetPoint('BOTTOMLEFT',22,50);dialog.feedback:SetWidth(515);dialog.feedback:SetJustifyH('LEFT')
 local cancel=ctx.StyledButton(dialog,'Cancel',100,28,false,function() dialog:Hide() end)
 cancel:SetPoint('BOTTOMRIGHT',-18,15)
 local confirm=ctx.StyledButton(dialog,'OK',100,28,true,function()
  local text=dialog.kind=='box' and box:GetText() or line:GetText()
  if dialog.kind=='confirm' then text='' end
  if dialog.onOK then
   local ok,message=dialog.onOK(text)
   if ok==false then dialog.feedback:SetText(message or 'Unable to apply that change.') return end
   if ok=='keep-open' then return end
  end
  dialog:Hide()
 end)
 confirm:SetPoint('RIGHT',cancel,'LEFT',-8,0)
 line:SetScript('OnEnterPressed',function() confirm:Click() end)
 line:SetScript('OnEscapePressed',function() dialog:Hide() end)
 box:SetScript('OnEscapePressed',function() dialog:Hide() end)
 dialog.line,dialog.box,dialog.scrollFrame,dialog.confirm,dialog.cancel=line,box,scrollFrame,confirm,cancel
 -- opts: title, message, kind ('line'|'box'|'confirm'), text, max, okLabel, readOnly, onOK
 function dialog:Open(opts)
  self.kind=opts.kind or 'line'
  self.onOK=opts.onOK
  self.title:SetText(opts.title or '')
  self.message:SetText(opts.message or '')
  self.feedback:SetText('')
  line:SetShown(self.kind=='line');scrollFrame:SetShown(self.kind=='box');boxBg:SetShown(self.kind=='box')
  line:SetMaxLetters(opts.max or 64);line:SetText(opts.text or '')
  box:SetText(opts.text or '')
  confirm.label:SetText(opts.okLabel or 'OK')
  confirm:SetShown(not opts.readOnly)
  cancel.label:SetText(opts.readOnly and 'Close' or 'Cancel')
  self:Show()
  if self.kind=='line' then line:SetFocus();line:HighlightText()
  elseif self.kind=='box' then box:SetFocus();if opts.readOnly then box:HighlightText() end end
 end
 dialog:Hide()
 frame.categoryDialog=dialog
 return dialog
end

local SORT_LABELS={default='Item order',name='Name',quality='Quality',count='Stack size',ilvl='Item level'}

function ns.BuildCategorySettings(ctx)
 ctx.frame.ResetCategoryPreferences=nil
 local cats=ns.InventoryCategories
 local info,AddButton,Label,Register,Render=ctx.info,ctx.AddButton,ctx.Label,ctx.Register,ctx.Render
 if not cats or not cats.CreateCategory then
  info:SetText('Category engine is not loaded. Check your TOC.')
  return
 end
 local pm=ns.ProfileManager
 local profileName=pm and pm.GetActiveProfileName and pm:GetActiveProfileName() or 'Default'
 local editable,lockMessage=cats.ActiveEditableProfile()
 local needsConfirm=not editable and cats:NeedsSharedLayoutConfirmation(profileName)
 local selected=ns.ArmoryCategorySelected
 if not selected or not cats:CategoryExists(selected) then
  selected='Equipment';ns.ArmoryCategorySelected=selected
 end
 local custom=cats:IsCustom(selected)
 local builtinCollision=custom and cats.IsBuiltin and cats:IsBuiltin(selected)
 local categoryKind=builtinCollision and 'Built-in + custom rule' or (custom and 'Custom' or 'Built-in')

 local function rerender(message)
  ns.ArmoryCategoryMessage=message
  Render('Bags','Categories')
 end
 local function apply(ok,message)
  if ok then rerender() else rerender(message or 'Change was not applied.') end
  if ns.InventoryWindow and ns.InventoryWindow.Refresh then ns.InventoryWindow:Refresh(true) end
  if ns.BankWindow and ns.BankWindow.Refresh then ns.BankWindow:Refresh() end
 end

 local status=ns.ArmoryCategoryMessage
 ns.ArmoryCategoryMessage=nil
 info:SetText(status or ('One category configuration for the profile "'..profileName..'" is shared by Inventory, Character Bank, Warband Bank and Account Inventory.'
  ..'\nAutomatic rules use Retail item class information. Crafting materials and recipes are grouped by their classified subtype; unknown metadata falls back to Miscellaneous or Other Professions. Manual assignments and custom rules keep precedence.'
  ..(editable and '' or ' Read-only: '..tostring(lockMessage))))

 local function button(text,x,y,width,callback,needsEdit)
  local b=AddButton(text,x,y,width,callback)
  if needsEdit then b:SetDisabledState(not editable) end
  return b
 end
 local function dialog() return ensureDialog(ctx) end
 function ctx.frame:ResetCategoryPreferences()
  if not editable then rerender(tostring(lockMessage));return end
  local resets={
   function() return cats:SetSortMode(selected,'default') end,
   function() return cats:SetPinned(selected,false) end,
   function() return cats:SetCollapsed(selected,false) end,
   function() return cats:SetLayoutOption('categoryPresentation','flat') end,
   function() return cats:SetPreviewGroupBy(selected,'None') end,
  }
  if custom then resets[#resets+1]=function() return cats:SetPriority(selected,0) end end
  if cats:IsHidden(selected) then resets[#resets+1]=function() return cats:SetHidden(selected,false) end end
  for _,reset in ipairs(resets) do
   local ok,message=reset()
   if not ok then rerender(message or 'Unable to reset category preferences.');return end
  end
  rerender()
 end

 -- Row 1: selection and creation
 ctx.AddMenu('Category: '..selected,248,-190,250,function()
  if not (MenuUtil and MenuUtil.CreateContextMenu) then return end
  MenuUtil.CreateContextMenu(UIParent,function(_,root)
   for _,name in ipairs(cats:GetAllNames()) do
    local mark=(cats:IsCustom(name) and ' (custom)' or '')..(cats:IsHidden(name) and ' (hidden)' or '')
    root:CreateButton(name..mark,function() ns.ArmoryCategorySelected=name;rerender() end)
   end
  end)
 end)
 button('New Category',506,-190,140,function()
  dialog():Open({title='New Category',message='Names are 1-24 characters. Add a search rule afterwards, or assign items manually.',kind='line',max=24,
   onOK=function(text)
    local ok,message=cats:CreateCategory(text,'')
    if not ok then return false,message end
    ns.ArmoryCategorySelected=text:gsub('^%s+',''):gsub('%s+$','')
    apply(true)
   end})
 end,true)
 button('Rename',654,-190,120,function()
  dialog():Open({title='Rename Category',
   message=builtinCollision
    and 'Renames the custom rule/category only; the built-in category, manual assignments and display settings keep "'..selected..'".'
    or 'Renames the custom category everywhere it is referenced.',
   kind='line',max=24,text=selected,
   onOK=function(text)
    local ok,message=cats:RenameCategory(selected,text)
    if not ok then return false,message end
    ns.ArmoryCategorySelected=text:gsub('^%s+',''):gsub('%s+$','')
    apply(true)
   end})
 end,true):SetDisabledState(not editable or not custom)
 button('Delete',782,-190,120,function()
  dialog():Open({title='Delete "'..selected..'"?',kind='confirm',okLabel='Delete',
   message=builtinCollision
     and 'Removes the colliding custom rule. The built-in category, manual assignments and display settings remain.'
    or 'Deletes this custom category and its manual assignments. Items are not touched; they fall back to built-in categories.',
   onOK=function()
    local ok,message=cats:DeleteCategory(selected)
    if not ok then return false,message end
    ns.ArmoryCategorySelected='Equipment'
    apply(true)
   end})
 end,true):SetDisabledState(not editable or not custom)

 if needsConfirm then
  AddButton('Confirm Shared Profile Editing',248,-226,300,function()
   if cats:ConfirmSharedLayoutEditing(profileName) then rerender() end
  end,true)
 end

 -- Summary
 local items=ns.InventoryData and ns.InventoryData.GetItems and ns.InventoryData:GetItems(ns.InventoryData:GetKey()) or {}
 local count,samples=cats:PreviewCategory(selected,items,4)
 local assigned=#cats:GetAssignments(selected)
 local summary=Register(Label(ctx.frame,'',12,.9,.88,.78))
 summary:SetPoint('TOPLEFT',250,-264);summary:SetWidth(660);summary:SetJustifyH('LEFT');summary:SetWordWrap(true)
 summary:SetText(selected..'  |  '..categoryKind..'  |  Priority '..cats:GetPriority(selected)
  ..'  |  Manual items '..assigned..'  |  Current inventory: '..count..' item(s)'
  ..(#samples>0 and ('  e.g. '..table.concat(samples,', ')) or '')
  ..(custom and ('\nRule: '..(cats:GetRule(selected)~='' and cats:GetRule(selected) or '(none)')) or ''))

 -- Row 2: rule, priority
 button('Edit Search Rule',248,-312,180,function()
  dialog():Open({title='Search Rule for "'..selected..'"',kind='line',max=200,text=cats:GetRule(selected),
   message='Terms separated by ; (any term matches). Examples: potion  |  type:armor  |  subtype:cloth  |  slot:head  |  quality>=epic  |  ilvl>=600  |  name:flask. Matching is case-insensitive. Manual assignments win over rules; higher priority wins between rules.',
   onOK=function(text)
    local ok,message=cats:SetRule(selected,text)
    if not ok then return false,message end
    local matched,sample=cats:PreviewRule(text,items,4)
    apply(true)
    ns.ArmoryCategoryMessage='Rule saved. It matches '..matched..' item(s) in the current inventory'..(#sample>0 and (': '..table.concat(sample,', ')) or '')..'.'
    Render('Bags','Categories')
   end})
 end,true):SetDisabledState(not editable or not custom)
 ctx.AddNumber('Priority',cats:GetPriority(selected),-99,99,1,436,-312,208,function(value)
  apply(cats:SetPriority(selected,value))
 end):SetDisabledState(not editable or not custom)
 local sortChoices={}
 for _,mode in ipairs(cats.SORT_MODES) do sortChoices[#sortChoices+1]={mode,SORT_LABELS[mode]} end
 ctx.AddChoice('Sort',cats:GetSortMode(selected),sortChoices,652,-312,250,function(value)
  apply(cats:SetSortMode(selected,value))
 end):SetDisabledState(not editable)

 -- Row 3: placement and visibility
 button('Move Up',248,-365,110,function() apply(cats:MoveCategory(selected,-1)) end,true)
 button('Move Down',366,-365,110,function() apply(cats:MoveCategory(selected,1)) end,true)
 ctx.AddToggle('Pinned',cats:IsPinned(selected),484,-365,130,function()
  apply(cats:SetPinned(selected,not cats:IsPinned(selected)))
 end):SetDisabledState(not editable)
 ctx.AddToggle('Visible',not cats:IsHidden(selected),622,-365,130,function()
  apply(cats:SetHidden(selected,not cats:IsHidden(selected)))
 end):SetDisabledState(not editable)
 ctx.AddToggle('Collapsed',cats:IsCollapsed(selected),760,-365,142,function()
  apply(cats:SetCollapsed(selected,not cats:IsCollapsed(selected)))
 end)

 -- Row 4: manual assignments and subgroup
 button('Assign Item...',248,-405,150,function()
  local cursorText
  if type(GetCursorInfo)=='function' then
   local kind,id=GetCursorInfo()
   if kind=='item' and type(id)=='number' then cursorText=tostring(id) end
  end
  dialog():Open({title='Assign Item to "'..selected..'"',kind='line',max=200,text=cursorText or '',
   message='Paste an item link, item ID or exact item name. Holding an item on the cursor pre-fills its ID (place it back afterwards). Assignments only change how items are displayed.',
   onOK=function(text)
    local id=parseItemID(text)
    if not id then return false,'Could not recognise that item.' end
    local ok,message=cats:AssignItem(id,selected)
    if not ok then return false,message end
    apply(true)
   end})
 end,true)
 button('Remove Assignment...',406,-405,190,function()
  if not (MenuUtil and MenuUtil.CreateContextMenu) then return end
  local list=cats:GetAssignments(selected)
  MenuUtil.CreateContextMenu(UIParent,function(_,root)
   if #list==0 then root:CreateTitle('No manual items in '..selected) end
   for _,id in ipairs(list) do
    root:CreateButton(itemName(id),function() apply(cats:UnassignItem(id)) end)
   end
  end)
 end,true)
 local groupChoices={'None','Expansion','Type','Slot','Quality','Upgrade Track'}
 local groupOptions={}
 for _,option in ipairs(groupChoices) do groupOptions[#groupOptions+1]={option,option} end
 ctx.AddChoice('Group By',cats:GetGroupBy(selected),groupOptions,604,-405,298,function(value)
  cats:SetPreviewGroupBy(selected,value);rerender()
 end)
 local sample=Register(Label(ctx.frame,'Group By preview: '..cats:PreviewDescription(selected)..'  (Apply saves, Cancel discards)',11,.78,.77,.70))
 sample:SetPoint('TOPLEFT',250,-445)

 -- Row 5: presets, import/export, reset
 button('Presets...',248,-475,130,function()
  if not (MenuUtil and MenuUtil.CreateContextMenu) then return end
  local names=cats:ListPresets()
  MenuUtil.CreateContextMenu(UIParent,function(_,root)
   root:CreateButton('Save current as preset...',function()
    dialog():Open({title='Save Category Preset',kind='line',max=24,message='Presets are stored for your account and can be loaded into any editable profile.',
     onOK=function(text)
      local ok,message=cats:SavePreset(text)
      if not ok then return false,message end
      rerender('Preset saved.')
     end})
   end)
   local load=root:CreateButton('Load preset')
   local delete=root:CreateButton('Delete preset')
   if #names==0 then load:CreateTitle('No presets saved');delete:CreateTitle('No presets saved') end
   for _,name in ipairs(names) do
    load:CreateButton(name,function()
     if not editable then rerender(tostring(lockMessage)) return end
     dialog():Open({title='Load "'..name..'"?',kind='confirm',okLabel='Load',
      message='Replaces the category configuration of profile "'..profileName..'".',
      onOK=function() local ok,message=cats:LoadPreset(name) apply(ok,message) end})
    end)
    delete:CreateButton(name,function() local ok,message=cats:DeletePreset(name) rerender(ok and 'Preset deleted.' or message) end)
   end
  end)
 end)
 AddButton('Export',386,-475,100,function()
  dialog():Open({title='Export Categories',kind='box',readOnly=true,text=cats:ExportConfig(),
   message='Copy this text (Ctrl+C) to share the configuration of profile "'..profileName..'".'})
 end)
 local function importCategories(replace)
  dialog():Open({title=replace and 'Replace Categories' or 'Import Categories',kind='box',okLabel='Preview',
   message='Paste an Armory category export. Nothing changes until you confirm the preview.',
   onOK=function(text)
    local summary,message=cats:PreviewImport(text)
    if not summary then return false,message end
    local collisions=#summary.collisions>0 and table.concat(summary.collisions,', ') or 'None'
    local names=#summary.names>0 and table.concat(summary.names,', ') or 'None'
    if summary.categories>#summary.names then names=names..', ...' end
    dialog():Open({title=replace and 'Replace Category Configuration?' or 'Import Categories?',
     kind='confirm',okLabel=replace and 'Replace' or 'Import',
     message=('Categories (%d): %s. Assignments: %d. Conflicting assignments: %d. Duplicate names: %s. %s'):format(
      summary.categories,names,summary.assignments,summary.assignmentConflicts,collisions,replace
       and 'This REPLACES the profile category configuration.'
       or 'Existing categories, built-in settings and assignments are preserved; duplicate names cannot be merged.'),
     onOK=function()
      local active=pm and pm.GetActiveProfileName and pm:GetActiveProfileName() or 'Default'
      if active~=profileName then return false,'The active profile changed. Close this dialog and preview again.' end
      local ok,err=cats:ImportConfig(text,replace and 'replace' or 'merge')
      if not ok then return false,err end
      apply(true)
     end})
    return 'keep-open'
   end})
 end
 button('Import',494,-475,100,function() importCategories(false) end,true)
 button('Replace...',602,-475,105,function() importCategories(true) end,true)
 button('Reset All',715,-475,120,function()
  dialog():Open({title='Reset Category Settings?',kind='confirm',okLabel='Reset',
   message='Removes all custom categories, manual assignments, ordering, pinning, visibility, collapse, sort and Group By settings for profile "'..profileName..'". Items are not affected.',
   onOK=function() local ok,message=cats:ResetCategories() apply(ok,message) end})
 end,true)

 -- Row 6: Group By apply/cancel (staged preview)
 AddButton('Apply Group By',248,-525,200,function()
  local name=profileName
  if name=='Default' then rerender('Default profile is read-only. Create a profile first.') return end
  cats:ApplyPreview()
  apply(true)
 end,true)
 AddButton('Cancel Group By Preview',456,-525,230,function() cats:DiscardPreview();rerender() end)
 local presentation=cats:GetLayoutSettings().categoryPresentation
 local presentationLabels={flat='Flat',hierarchical='Hierarchy',expansion='Hierarchy + Expansion'}
 local presentationChoices={}
 for _,value in ipairs({'flat','hierarchical','expansion'}) do
  presentationChoices[#presentationChoices+1]={value,presentationLabels[value]}
 end
 ctx.AddChoice('View',presentation,presentationChoices,694,-525,208,function(value)
  local ok,message=cats:SetLayoutOption('categoryPresentation',value)
  apply(ok,message)
 end):SetDisabledState(not editable)
end
