--!strict
-- Obstáculos de la carretera: conecta ObstacleField con Config y con Workspace.World.
-- Quién aparece y cuándo lo decide quien llama a spawn. Por ahora lo usa Track para la pista provisional.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)
local ObstacleField = require(script.Parent.ObstacleField)

export type Interface = ObstacleField.Field

local function getWorld(): Instance
	local world = workspace:FindFirstChild("World")
	if not world then
		local created = Instance.new("Folder")
		created.Name = "World"
		created.Parent = workspace
		world = created
	end
	return world :: Instance
end

local Obstacles: Interface = ObstacleField.new(getWorld, {
	sizes = {
		Car = Vector3.new(Config.CAR_WIDTH, Config.CAR_HEIGHT, Config.CAR_LENGTH),
		Truck = Vector3.new(Config.TRUCK_WIDTH, Config.TRUCK_HEIGHT, Config.TRUCK_LENGTH),
	},
	laneX = Config.LANE_X,
	laneWidth = Config.LANE_WIDTH,
	roadY = Config.ROAD_Y,
	recycleBehind = Config.RECYCLE_BEHIND,
})

return Obstacles
