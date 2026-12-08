--!strict
-- DEV (temporal): valores que el panel F2 cambia en vivo, solo en Studio. Arrancan con los de Config.
-- Para quitarlo: borrar Tune.luau, client/DevPanel.luau y server/DevTune.luau, y cambiar `Tune.v.X` por `Config.X`.
-- Cada lado (servidor y cliente) tiene su copia: los valores `server` los cambia el servidor vía remote.
local Config = require(script.Parent.Config)

export type Def = { key: string, label: string, min: number, max: number, step: number, server: boolean }

local Tune = {}

Tune.DEFS = {
	{ key = "PHONE_BLUR", label = "Desenfoque del móvil", min = 0, max = 40, step = 1, server = false },
	{ key = "FOV_MAX", label = "FOV a toda velocidad", min = 70, max = 120, step = 1, server = false },
	{ key = "CAR_SPEED_MULT", label = "Velocidad coche (x)", min = 0.3, max = 3, step = 0.05, server = true },
	{ key = "CAR_ACCEL", label = "Aceleración coche", min = 5, max = 200, step = 5, server = true },
	{ key = "CAR_STEER", label = "Giro perdido a velocidad", min = 0, max = 0.9, step = 0.05, server = true },
	{ key = "CAR_GRIP", label = "Agarre ruedas", min = 0.2, max = 3, step = 0.05, server = true },
	{ key = "NPC_SPEED_MULT", label = "Velocidad tráfico (x)", min = 0, max = 3, step = 0.05, server = true },
	{ key = "LIGHT_CYCLE", label = "Semáforo (s por fase)", min = 4, max = 40, step = 1, server = true },
	{ key = "HIT_SPEED", label = "Golpe coche: vel. mín.", min = 0, max = 80, step = 1, server = true },
	{ key = "WALL_HIT_SPEED", label = "Golpe pared: vel. mín.", min = 0, max = 150, step = 1, server = true },
	{ key = "PED_HIT_SPEED", label = "Atropello: vel. mín.", min = 0, max = 60, step = 1, server = true },
	{ key = "INVULNERABLE_TIME", label = "Invulnerable tras golpe (s)", min = 0, max = 8, step = 0.5, server = true },
	{ key = "NEAR_MISS_RADIUS_MULT", label = "Radio casi-choque (x)", min = 0.5, max = 4, step = 0.1, server = true },
	{ key = "COINS_PER_METER", label = "Monedas por metro", min = 0, max = 2, step = 0.05, server = true },
} :: { Def }

Tune.v = {} :: { [string]: number }

local byKey: { [string]: Def } = {}
for _, def in Tune.DEFS do
	local default = (Config :: any)[def.key]
	assert(type(default) == "number", `Tune: {def.key} no existe en Config`)
	Tune.v[def.key] = default
	byKey[def.key] = def
end

function Tune.def(key: string): Def?
	return byKey[key]
end

return Tune
