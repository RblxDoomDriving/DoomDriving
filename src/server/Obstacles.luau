--!strict
-- Obstáculos de la carretera: conecta ObstaclePool con Config y con Workspace.World.
-- Quién aparece y cuándo lo decide quien llama a spawn. Todavía no se carga desde init.server.luau:
-- los bloques de la pista provisional siguen en Track.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)
local Constants = require(script.Parent.Constants)
local ObstaclePool = require(script.Parent.ObstaclePool)

export type Interface = {
	init: () -> (),
	start: () -> (),
	spawn: (kind: string, lane: number, z: number) -> Part,
	update: (playerZ: number) -> (),
	destroy: () -> (),
}

local pool: ObstaclePool.Pool?
local folder: Folder?

local function getWorld(): Instance
	local world = workspace:FindFirstChild("World")
	if not world then
		world = Instance.new("Folder")
		world.Name = "World"
		world.Parent = workspace
	end
	return world
end

local Obstacles: Interface = {
	init = function()
		if pool then
			return
		end
		local container = Instance.new("Folder")
		container.Name = "Obstacles"
		container.Parent = getWorld()
		folder = container
		pool = ObstaclePool.new({
			sizes = Constants.Obstacles.SIZES,
			laneX = Config.LANE_X,
			laneWidth = Config.LANE_WIDTH,
			roadY = Config.ROAD_Y,
			recycleBehind = Constants.Obstacles.RECYCLE_BEHIND,
			parent = container,
		})
	end,

	start = function() end, -- los patrones de aparición van en otro ticket

	-- kind: "Car" o "Truck". lane: 1 a 3. z: centro del obstáculo.
	spawn = function(kind, lane, z)
		return assert(pool, "Falta llamar a Obstacles.init()").spawn(kind, lane, z)
	end,

	-- Recicla los que quedaron atrás. playerZ: posición del jugador en Z, real o simulada.
	update = function(playerZ)
		assert(pool, "Falta llamar a Obstacles.init()").update(playerZ)
	end,

	destroy = function()
		if pool then
			pool.destroy()
			pool = nil
		end
		if folder then
			folder:Destroy()
			folder = nil
		end
	end,
}

return Obstacles
