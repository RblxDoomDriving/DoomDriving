--!strict
-- Esqueleto de carretera. Track conserva la implementación actual.
export type Interface = {
	init: () -> (),
	start: () -> (),
	destroy: () -> (),
}

local Road: Interface = {
	init = function() end,
	start = function() end,
	destroy = function() end,
}

return Road
