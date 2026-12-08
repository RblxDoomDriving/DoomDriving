--!strict
-- Mejoras de la tienda y su efecto. Puro: el servidor decide con esto y el cliente lo muestra.
local Stats = {}

export type Upgrade = { id: string, name: string, desc: string, max: number, cost: number }
export type Levels = { [string]: number }
export type Computed = {
	maxSpeed: number,
	steerAssist: number, -- se resta a Config.CAR_STEER: menos giro perdido a velocidad
	lives: number,
	likeCoins: number,
	nearMissRadius: number,
}

Stats.UPGRADES = {
	{ id = "engine", name = "Motor", desc = "Más velocidad punta", max = 5, cost = 150 },
	{ id = "handling", name = "Manejo", desc = "Giras mejor a toda velocidad", max = 5, cost = 120 },
	{ id = "armor", name = "Blindaje", desc = "+1 vida por nivel", max = 2, cost = 600 },
	{ id = "battery", name = "Batería", desc = "Más monedas por like", max = 5, cost = 100 },
	{ id = "radar", name = "Radar", desc = "Casi-choques desde más lejos", max = 5, cost = 130 },
} :: { Upgrade }

local byId: { [string]: Upgrade } = {}
for _, u in Stats.UPGRADES do
	byId[u.id] = u
end

function Stats.get(id: string): Upgrade?
	return byId[id]
end

-- Precio del siguiente nivel, o nil si no existe o ya está al máximo.
function Stats.cost(id: string, level: number): number?
	local u = byId[id]
	if not u or level >= u.max then
		return nil
	end
	return math.floor(u.cost * (level + 1) ^ 1.6)
end

function Stats.compute(levels: Levels): Computed
	local function lv(id: string): number
		return math.clamp(levels[id] or 0, 0, byId[id].max)
	end
	return {
		maxSpeed = 100 + 12 * lv("engine"),
		steerAssist = 0.04 * lv("handling"),
		lives = 3 + lv("armor"),
		likeCoins = 2 + lv("battery"),
		nearMissRadius = 9 + 1.5 * lv("radar"),
	}
end

do -- Self-check al cargar
	assert(Stats.cost("engine", 0) == 150, "precio base mal")
	assert(Stats.cost("armor", 2) == nil, "nivel máximo con precio")
	assert(Stats.cost("nope", 0) == nil, "mejora inexistente con precio")
	assert(Stats.compute({}).lives == 3, "vidas base mal")
	assert(Stats.compute({ armor = 99 }).lives == 5, "nivel fuera de rango sin acotar")
end

return Stats
