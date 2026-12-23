--!strict
-- Cruce de un peatón, un animal o un objeto: dónde está y qué carril ocupa en cada momento.
-- Solo calcula: no toca el mundo ni lee Config (tests/specs/Crossing.spec.luau). ObstaclePool mueve las piezas.
export type Path = {
	fromX: number,
	toX: number,
	laneX: { number }, -- centro de cada carril
	speed: number, -- studs/s
	warning: number, -- segundos avisando, sin moverse, antes de salir
}
export type Phase = "Warning" | "Moving" | "Done"
export type State = { x: number, lane: number, phase: Phase }

local Crossing = {}

-- X de un carril. 0 es el borde izquierdo de la calzada y #laneX + 1 el derecho: un carril más allá del último.
function Crossing.xOf(laneX: { number }, lane: number): number
	local count = #laneX
	assert(count >= 2, "Hacen falta dos carriles para saber dónde quedan los bordes")
	if lane == 0 then
		return 2 * laneX[1] - laneX[2]
	elseif lane == count + 1 then
		return 2 * laneX[count] - laneX[count - 1]
	end
	return assert(laneX[lane], `Carril inexistente: {lane}`)
end

-- Carril con el centro más cercano a `x`; en empate, el de menor índice (docs/contratos.md, "Carril durante la
-- transición"). Fuera de la calzada da el carril del borde.
function Crossing.laneAt(laneX: { number }, x: number): number
	local nearest = 1
	for lane, center in laneX do
		if math.abs(center - x) < math.abs(laneX[nearest] - x) then
			nearest = lane
		end
	end
	return nearest
end

-- elapsed: segundos desde que empezó el aviso.
function Crossing.at(path: Path, elapsed: number): State
	local distance = path.toX - path.fromX
	local moved = math.clamp((elapsed - path.warning) * path.speed, 0, math.abs(distance))
	local x = path.fromX + math.sign(distance) * moved
	return {
		x = x,
		lane = Crossing.laneAt(path.laneX, x),
		phase = if elapsed < path.warning then "Warning" elseif moved < math.abs(distance) then "Moving" else "Done",
	}
end

return Crossing
