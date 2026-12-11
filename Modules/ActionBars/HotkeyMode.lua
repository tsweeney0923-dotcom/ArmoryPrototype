-- Hotkey mode foundation: intentionally non-mutating until secure binding
-- integration and conflict/rollback handling are validated in-game.
local _,ns=...
ns.HotkeyMode={active=false}
function ns.HotkeyMode:Open()
 if InCombatLockdown and InCombatLockdown() then return false end
 self.active=true
 print('Armory Hotkey Mode: binding assignment is not enabled in this foundation.')
 return true
end
function ns.HotkeyMode:Close() self.active=false end
