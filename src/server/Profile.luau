--!strict
-- Esqueleto de perfil. No carga ni guarda datos de jugadores.
export type Interface = {
	init: () -> (),
	start: () -> (),
	destroy: () -> (),
}

local Profile: Interface = {
	init = function() end,
	start = function() end,
	destroy = function() end,
}

return Profile
