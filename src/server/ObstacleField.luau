--!strict
-- Ciclo de vida de los obstáculos sobre un mundo: carpeta, pool e identidades. No lee Config ni workspace,
-- así se prueba con TestEZ (tests/specs/ObstacleField.spec.luau). Obstacles lo conecta al juego.
local ObstaclePool = require(script.Parent.ObstaclePool)

export type Settings = {
	sizes: { [string]: Vector3 },
	laneX: { number },
	laneWidth: number,
	roadY: number,
	recycleBehind: number,
	crossing: { warning: number, speeds: { [string]: number } },
}
export type Field = {
	init: () -> (),
	start: () -> (),
	spawn: (kind: string, lane: number, z: number, segmentId: string) -> Part,
	cross: (kind: string, from: number, to: number, z: number, segmentId: string) -> Part,
	step: (dt: number) -> (),
	update: (playerZ: number) -> (),
	destroy: () -> (),
}

local ObstacleField = {}

local FOLDER = "Obstacles"
-- El contador vive en el mundo y no en el módulo: sigue tras destroy y lo comparten las copias del módulo
-- (la barra de comandos de Studio carga la suya), así ningún ObstacleId se repite en el servidor.
local COUNTER = "LastObstacleId"

-- getWorld: devuelve el contenedor del mundo (Workspace.World), creándolo si falta.
function ObstacleField.new(getWorld: () -> Instance, settings: Settings): Field
	local pool: ObstaclePool.Pool?
	local folder: Instance?

	local function active(): ObstaclePool.Pool
		return assert(pool, "Falta llamar a Obstacles.init()")
	end

	return {
		init = function()
			if pool then
				return
			end
			local world = getWorld()
			local container = world:FindFirstChild(FOLDER)
			if not container then
				local created = Instance.new("Folder")
				created.Name = FOLDER
				created.Parent = world
				container = created
			end
			folder = container
			pool = ObstaclePool.new({
				sizes = settings.sizes,
				laneX = settings.laneX,
				laneWidth = settings.laneWidth,
				roadY = settings.roadY,
				recycleBehind = settings.recycleBehind,
				crossing = settings.crossing,
				parent = container :: Instance,
				nextId = function()
					local id = ((world:GetAttribute(COUNTER) :: number?) or 0) + 1
					world:SetAttribute(COUNTER, id)
					return id
				end,
			})
		end,

		start = function() end, -- los patrones de aparición van en otro ticket

		-- Coloca un obstáculo quieto. lane: 1 a 3. z: centro del obstáculo. segmentId: tramo vivo en el que cae entero.
		spawn = function(kind, lane, z, segmentId)
			return active().spawn(kind, lane, z, segmentId)
		end,

		-- Hace cruzar a un "Pedestrian", "Dog", "Cow" o "Ball". from y to: carril 1 a 3, 0 para el borde izquierdo y
		-- 4 para el derecho. Empieza avisando nada más llamar: quien llama elige el momento y un sitio sin obstáculos.
		cross = function(kind, from, to, z, segmentId)
			return active().cross(kind, from, to, z, segmentId)
		end,

		-- Mueve lo que está cruzando. dt: segundos desde la llamada anterior.
		step = function(dt)
			active().step(dt)
		end,

		-- Recicla los que quedaron atrás. playerZ: Z del jugador, real o simulada; con varios, la del último.
		update = function(playerZ)
			active().update(playerZ)
		end,

		destroy = function()
			if pool then
				pool.destroy()
				pool = nil
			end
			-- También la carpeta que dejó otra copia del módulo: si no, al reconstruir la pista quedarían repetidos.
			local current = folder or getWorld():FindFirstChild(FOLDER)
			if current then
				current:Destroy()
			end
			folder = nil
		end,
	}
end

return ObstacleField
