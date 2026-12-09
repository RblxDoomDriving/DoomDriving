--!strict
-- Esqueleto del teléfono del juego, no de controles táctiles. Phone sigue activo.
export type Interface = {
	init: () -> (),
	start: () -> (),
	destroy: () -> (),
}

local Mobile: Interface = {
	init = function() end,
	start = function() end,
	destroy = function() end,
}

return Mobile
