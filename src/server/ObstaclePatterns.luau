--!strict
-- Decide qué obstáculos lleva cada fila y a qué distancia va de la anterior, siempre con salida.
-- No crea nada ni lee Config: recibe las medidas en `settings` (tests/specs/ObstaclePatterns.spec.luau).
-- Garantía: desde cualquier carril libre de una fila da tiempo a llegar a uno libre de la siguiente,
-- reaccionando primero y cambiando de carril solo en el hueco entre las dos, sin rozar ninguna.
export type Settings = {
	lengths: { [string]: number }, -- largo en studs de cada Kind que puede salir
	laneCount: number,
	startLane: number, -- carril en el que empieza el jugador
	carLength: number, -- largo del coche del jugador
	laneChangeTime: number, -- segundos que tarda en cambiar un carril
	reactionTime: number, -- segundos para ver la fila y decidir
	relaxTime: number, -- segundos de más entre filas con densidad 0; con densidad 1 no sobra nada
	random: () -> number, -- azar en [0, 1)
	speedGain: number?, -- studs/s que gana el coche por stud recorrido mientras acelera; sin él, 0
	maxSpeed: number?, -- tope de velocidad en studs/s; sin él, no hay tope
}
-- gap: studs entre el centro de la fila anterior y el de esta. En la primera, desde el centro del coche.
export type Row = { gap: number, obstacles: { { kind: string, lane: number } } }
export type Patterns = {
	-- speed: la del coche al pasar por la fila anterior (en la primera, la que lleva ahora), en studs/s.
	-- Si el coche acelera, hay que dar speedGain: la distancia se calcula con la velocidad a la que llegará.
	-- density: de 0 (fácil) a 1 (difícil).
	next: (speed: number, density: number) -> Row,
}

local ObstaclePatterns = {}

-- Cambios de carril que hacen falta en el peor caso para ir de un carril libre de `from` al más cercano de `to`.
local function worstChanges(from: { number }, to: { number }): number
	local worst = 0
	for _, lane in from do
		local nearest = math.huge
		for _, target in to do
			nearest = math.min(nearest, math.abs(target - lane))
		end
		worst = math.max(worst, nearest)
	end
	return worst
end

function ObstaclePatterns.new(settings: Settings): Patterns
	local laneCount, random = settings.laneCount, settings.random
	assert(laneCount >= 2, "Con menos de 2 carriles no puede haber salida")
	assert(settings.startLane >= 1 and settings.startLane <= laneCount, "El carril de salida no existe")

	local speedGain, maxSpeed = settings.speedGain or 0, settings.maxSpeed or math.huge
	assert(speedGain >= 0 and speedGain < math.huge, "La aceleración por stud debe ser finita y no negativa")

	local kinds: { string } = {}
	for kind in settings.lengths do
		table.insert(kinds, kind)
	end
	assert(#kinds > 0, "Falta al menos un tipo de obstáculo")
	table.sort(kinds) -- el orden de un diccionario no está garantizado: así el mismo azar da lo mismo

	local free = { settings.startLane }
	local longest = 0 -- obstáculo más largo de la última fila

	local patterns = {}

	function patterns.next(speed: number, density: number): Row
		assert(speed > 0 and speed < math.huge, "La velocidad debe ser positiva y finita")
		assert(density == density and math.abs(density) < math.huge, "La densidad debe ser un número finito")
		density = math.clamp(density, 0, 1)

		-- Siempre hay al menos un obstáculo y al menos un carril libre.
		local blocked = 1
		for _ = 2, laneCount - 1 do
			if random() < density then
				blocked += 1
			end
		end

		local nextFree: { number } = {}
		for lane = 1, laneCount do
			table.insert(nextFree, lane)
		end
		local obstacles = {}
		local nextLongest = 0
		for _ = 1, blocked do
			local lane = assert(table.remove(nextFree, math.floor(random() * #nextFree) + 1))
			local kind = kinds[math.floor(random() * #kinds) + 1]
			table.insert(obstacles, { kind = kind, lane = lane })
			nextLongest = math.max(nextLongest, settings.lengths[kind])
		end

		local time = settings.reactionTime
			+ worstChanges(free, nextFree) * settings.laneChangeTime
			+ (1 - density) * settings.relaxTime
		local lengths = longest / 2 + nextLongest / 2 + settings.carLength
		-- El coche llega más rápido de lo que va ahora: llegada = speed + speedGain * gap, y gap = lengths + llegada * time.
		assert(speedGain * time < 1, "Con esa aceleración la distancia entre filas no tendría fin")
		local gap = (lengths + speed * time) / (1 - speedGain * time)
		if speed + speedGain * gap > maxSpeed then
			gap = lengths + math.max(speed, maxSpeed) * time
		end

		free, longest = nextFree, nextLongest
		return { gap = gap, obstacles = obstacles }
	end

	return patterns
end

return ObstaclePatterns
