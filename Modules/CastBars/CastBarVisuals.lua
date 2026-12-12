local _,ns=...
ns.CastBarVisuals=ns.CastBarVisuals or {}
function ns.CastBarVisuals:Refresh(unit)
 if ns.CastBars and ns.CastBars.RefreshAppearance then ns.CastBars:RefreshAppearance(unit) end
end
