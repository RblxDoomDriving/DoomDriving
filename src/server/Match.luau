--!strict
-- Esqueleto de partida. Race conserva las reglas actuales.
export type Interface = {
	init: () -> (),
	start: () -> (),
	destroy: () -> (),
}

local Match: Interface = {
	init = function() end,
	start = function() end,
	destroy = function() end,
}

return Match
