--!strict
-- Jugador de mentira de la escena de prueba: avanza solo por el tramo y cambia de carril cuando se le pide.
-- Solo lleva la cuenta, sin tocar el mundo (tests/specs/Scene.spec.luau). El cambio de carril es instantáneo:
-- el movimiento lateral de verdad es del sistema de carriles.
export type Settings = {
	length: number, -- studs del tramo
	laneCount: number,
	startLane: number,
	speedAt: (distance: number) -> number, -- studs/s según la distancia total
}
export type State = {
	distance: number, -- avance total; no se reinicia al dar la vuelta, así la velocidad sigue subiendo
	z: number, -- posición dentro del tramo
	lap: number, -- vueltas completas
	lane: number,
	speed: number,
}
export type Player = {
	state: () -> State,
	step: (dt: number) -> (),
	setLane: (lane: any) -> (),
	reset: () -> (),
}

local FakePlayer = {}

function FakePlayer.new(settings: Settings): Player
	local distance = 0
	local lane = settings.startLane

	return {
		state = function()
			return {
				distance = distance,
				z = distance % settings.length,
				lap = distance // settings.length,
				lane = lane,
				speed = settings.speedAt(distance),
			}
		end,

		step = function(dt)
			distance += settings.speedAt(distance) * dt
		end,

		-- Acepta cualquier valor porque también llega de un atributo editado a mano en Studio.
		setLane = function(value)
			if type(value) == "number" and value % 1 == 0 then -- descarta decimales, NaN e infinito
				lane = math.clamp(value, 1, settings.laneCount)
			end
		end,

		reset = function()
			distance = 0
			lane = settings.startLane
		end,
	}
end

return FakePlayer
