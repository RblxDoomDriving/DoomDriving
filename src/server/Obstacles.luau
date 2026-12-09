--!strict
-- Esqueleto de obstáculos. Track conserva los obstáculos actuales.
export type Interface = {
	init: () -> (),
	start: () -> (),
	destroy: () -> (),
}

local Obstacles: Interface = {
	init = function() end,
	start = function() end,
	destroy = function() end,
}

return Obstacles
