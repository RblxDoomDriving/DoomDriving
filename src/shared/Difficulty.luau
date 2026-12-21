--!strict
-- Curva de dificultad: cuánto corre el coche y cuántos obstáculos hay según la distancia recorrida.
-- Función pura: recibe los valores, que en el juego son los de Config: Difficulty.at(distancia, Config).
export type Curve = {
	INITIAL_SPEED: number,
	MAX_SPEED: number,
	SPEED_RAMP_DISTANCE: number,
	START_DENSITY: number,
	MAX_DENSITY: number,
	DENSITY_RAMP_DISTANCE: number,
}

local Difficulty = {}

-- Sube en línea recta de `from` a `to` y se queda en `to` al llegar a `length`.
local function ramp(distance: number, from: number, to: number, length: number): number
	-- Por detrás de la salida, o si la distancia no es un número (NaN no es igual a sí mismo): valores iniciales.
	if distance ~= distance or distance <= 0 then
		return from
	end
	-- El tope se devuelve tal cual: con decimales, la suma de abajo puede no llegar o pasarse por un pelo.
	if distance >= length then
		return to
	end
	return math.min(from + (to - from) * (distance / length), to)
end

-- distance: avance total de la partida en studs, no la Z local del coche (docs/contratos.md).
-- Devuelve la velocidad en studs/s y la densidad de obstáculos, de 0 a 1.
function Difficulty.at(distance: number, curve: Curve): (number, number)
	return ramp(distance, curve.INITIAL_SPEED, curve.MAX_SPEED, curve.SPEED_RAMP_DISTANCE),
		ramp(distance, curve.START_DENSITY, curve.MAX_DENSITY, curve.DENSITY_RAMP_DISTANCE)
end

return Difficulty
