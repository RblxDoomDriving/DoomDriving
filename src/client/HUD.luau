--!strict
-- Esqueleto del HUD. La interfaz actual permanece en init.client.luau.
export type Interface = {
	init: () -> (),
	start: () -> (),
	destroy: () -> (),
}

local HUD: Interface = {
	init = function() end,
	start = function() end,
	destroy = function() end,
}

return HUD
