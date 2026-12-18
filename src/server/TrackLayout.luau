--!strict
-- Dónde van los carros y camiones de la pista provisional. No toca el mundo: Track los coloca con Obstacles
-- y las reglas se prueban con TestEZ (tests/specs/TrackLayout.spec.luau).
export type Zone = { from: number, to: number, lane: number? } -- sin `lane`, la zona vale para todos los carriles
export type Settings = {
	random: () -> number, -- de 0 a 1; con la misma secuencia sale la misma pista
	laneCount: number,
	startLane: number,
	lengths: { [string]: number }, -- largo de "Car" y de "Truck"
	from: number, -- Z de la primera fila
	to: number, -- Z máxima
	step: number, -- studs entre filas
	doubleFrom: number, -- a partir de esta Z hay dos obstáculos por fila (con tres carriles o más)
	clear: { Zone }, -- zonas que deben quedar libres: rampa, puntos de reaparición
}
export type Placement = { kind: string, lane: number, z: number }

local TrackLayout = {}

-- Rampa de la pista provisional y hueco que se salta con ella, en studs.
TrackLayout.RAMP = table.freeze({ height = 6, length = 40, gap = 25 })

-- Studs que avanza el centro del carro desde que deja la rampa hasta que vuelve a la altura de la carretera.
-- Tiro parabólico sin rozamiento: en Studio llega algo menos.
function TrackLayout.jumpReach(speed: number, height: number, length: number, gravity: number): number
	local slope = math.sqrt(height * height + length * length)
	local up, forward = speed * height / slope, speed * length / slope
	local airTime = (up + math.sqrt(up * up + 2 * gravity * height)) / gravity
	return forward * airTime
end

local function fits(settings: Settings, kind: string, lane: number, z: number): boolean
	local half = settings.lengths[kind] / 2
	for _, zone in settings.clear do
		if (zone.lane == nil or zone.lane == lane) and z + half > zone.from and z - half < zone.to then
			return false
		end
	end
	return true
end

-- ¿Queda algún carril libre en las dos filas a la vez? Sin fila vecina no hay nada que esquivar.
local function sharesFreeLane(settings: Settings, a: { number }, b: { number }?): boolean
	if not b then
		return true
	end
	for lane = 1, settings.laneCount do
		if not table.find(a, lane) and not table.find(b, lane) then
			return true
		end
	end
	return false
end

function TrackLayout.obstacles(settings: Settings): { Placement }
	local rows: { { z: number, lanes: { number } } } = {}
	for z = settings.from, settings.to, settings.step do
		-- Un carril al azar entre el de salida y sus vecinos, sin salirse de la carretera.
		local lane = math.clamp(settings.startLane + math.floor(settings.random() * 3) - 1, 1, settings.laneCount)
		local lanes = if z > settings.doubleFrom and settings.laneCount > 2
			then { lane, lane % settings.laneCount + 1 }
			else { lane }
		table.insert(rows, { z = z, lanes = lanes })
	end

	local placements: { Placement } = {}
	for i, row in rows do
		local before, after = rows[i - 1], rows[i + 1]
		-- Un camión deja poco hueco hasta la fila siguiente: solo va donde se puede seguir recto por un carril.
		local truck = #row.lanes == 1
			and settings.random() < 0.5
			and sharesFreeLane(settings, row.lanes, before and before.lanes)
			and sharesFreeLane(settings, row.lanes, after and after.lanes)
		for _, lane in row.lanes do
			if truck and fits(settings, "Truck", lane, row.z) then
				table.insert(placements, { kind = "Truck", lane = lane, z = row.z })
			elseif fits(settings, "Car", lane, row.z) then
				table.insert(placements, { kind = "Car", lane = lane, z = row.z })
			end
		end
	end
	return placements
end

return TrackLayout
