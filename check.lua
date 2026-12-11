for _,p in ipairs({'Core/LayoutManager.lua','UI/LayoutEditor.lua','UI/SettingsPanel.lua','Character/CharacterSheet.lua','UI/Performance.lua','Modules/Minimap/Minimap.lua','Modules/Whispers/WhisperWindow.lua'}) do
 local f,e=loadfile('/mnt/data/tmp_layout_grid/'..p);assert(f,e);print('OK '..p)
end
