local _,ns=...
ns.CastBarPreview={}
function ns.CastBarPreview:Show(unit)
 if not ns.CastBars or not ns.CastBars.BuildFrames then return end
 ns.CastBars:BuildFrames()
 local f=ns.CastBars.frames[unit or 'player'];if not f then return end
 f.cast=nil;f.interrupted=false;f.text:SetText('Cast Bar Preview');f.bar:SetMinMaxValues(0,1);f.bar:SetValue(.65)
 f:Show()
end
function ns.CastBarPreview:Hide(unit)
 local f=ns.CastBars and ns.CastBars.frames and ns.CastBars.frames[unit or 'player']
 if f then f:Hide() end
end
