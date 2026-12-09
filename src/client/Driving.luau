--!strict
-- Esqueleto de conducción. Drive conserva la implementación actual.
export type Interface = {
	init: () -> (),
	start: () -> (),
	destroy: () -> (),
}

local Driving: Interface = {
	init = function() end,
	start = function() end,
	destroy = function() end,
}

return Driving
