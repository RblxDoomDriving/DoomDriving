--!strict
-- shortcut: pista provisional de bloques. Si ya existe Workspace.Track (mapa de Team Create) no crea nada;
-- cuando esté el mapa real, borrar este módulo.
-- Lo que debe tener el mapa real dentro de Workspace.Track:
--   * una pieza "Spawn" a ras de carretera, mirando (LookVector) en el sentido de la marcha;
--   * checkpoints con tag "Checkpoint" y atributo Index (1..N, el último es la meta),
--     con la base a ras de carretera y mirando en el sentido de la marcha.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)
local Constants = require(script.Parent.Constants)
local Obstacles = require(script.Parent.Obstacles)
local TrackLayout = require(script.Parent.TrackLayout)

local Track = {}

local WIDTH = Config.ROAD_WIDTH
local RAMP = TrackLayout.RAMP
local RAMP_END = 700 -- Z donde acaba la rampa y empieza el hueco
local CHECKPOINTS = { 200, 400, 600, 850, 1000, 1180 } -- el último es la meta

local function block(parent: Instance, name: string, size: Vector3, cf: CFrame, color: Color3): Part
	local p = Instance.new("Part")
	p.Name = name
	p.Anchored = true
	p.Size = size
	p.CFrame = cf
	p.Color = color
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p.Parent = parent
	return p
end

-- Orientada en el sentido de la marcha (+Z).
local function facingForward(pos: Vector3): CFrame
	return CFrame.lookAt(pos, pos + Vector3.zAxis)
end

function Track.build(): Folder
	local existing = workspace:FindFirstChild("Track")
	if existing and existing:IsA("Folder") then
		return existing
	end

	local folder = Instance.new("Folder")
	folder.Name = "Track"

	-- Carretera en dos tramos; el hueco entre ellos se salta con la rampa.
	-- Superficie en Config.ROAD_Y, algo por encima del suelo para que no parpadee (z-fighting).
	for _, seg in { { from = -20, to = RAMP_END }, { from = RAMP_END + RAMP.gap, to = 1200 } } do
		local length = seg.to - seg.from
		local z = (seg.from + seg.to) / 2
		local road = block(
			folder,
			"Road",
			Vector3.new(WIDTH, 2, length),
			CFrame.new(0, Config.ROAD_Y - 1, z),
			Color3.fromRGB(45, 45, 50)
		)
		road.Material = Enum.Material.Asphalt
		for _, side in { -1, 1 } do
			block(
				folder,
				"Wall",
				Vector3.new(2, 4, length),
				CFrame.new(side * (WIDTH / 2 + 1), 2, z),
				Color3.new(0.85, 0.85, 0.85)
			)
		end
	end

	-- Muro trasero: no se puede salir de la pista marcha atrás.
	block(folder, "Wall", Vector3.new(WIDTH + 4, 4, 2), CFrame.new(0, 2, -21), Color3.new(0.85, 0.85, 0.85))

	-- shortcut: asumo que la parte alta de la WedgePart queda en +Z; si sale al revés, girarla 180°.
	local ramp = Instance.new("WedgePart")
	ramp.Name = "Ramp"
	ramp.Anchored = true
	ramp.Size = Vector3.new(WIDTH, RAMP.height, RAMP.length)
	ramp.CFrame = CFrame.new(0, RAMP.height / 2, RAMP_END - RAMP.length / 2)
	ramp.Color = Color3.fromRGB(240, 200, 40)
	ramp.Parent = folder

	-- Carros y camiones en los carriles, misma pista siempre (semilla fija). Desde Z=900, dos por fila.
	-- Quedan libres la carrerilla, la rampa y su aterrizaje, y el carril central junto a cada checkpoint,
	-- donde se reaparece.
	local rng = Random.new(Constants.Track.OBSTACLE_SEED)
	local clear: { TrackLayout.Zone } = { { from = 610, to = 830 } }
	for _, z in CHECKPOINTS do
		table.insert(clear, { from = z - Config.CAR_LENGTH, to = z + Config.CAR_LENGTH, lane = Config.LANE_START })
	end
	Obstacles.destroy() -- si la pista se reconstruye, fuera los de antes
	Obstacles.init()
	for _, o in
		TrackLayout.obstacles({
			random = function()
				return rng:NextNumber()
			end,
			laneCount = Config.LANE_COUNT,
			startLane = Config.LANE_START,
			lengths = { Car = Config.CAR_LENGTH, Truck = Config.TRUCK_LENGTH },
			from = 80,
			to = 1150,
			step = 45,
			doubleFrom = 900,
			clear = clear,
		})
	do
		Obstacles.spawn(o.kind, o.lane, o.z, "pista")
	end

	local spawnPart =
		block(folder, "Spawn", Vector3.new(4, 1, 4), facingForward(Vector3.new(0, 0.5, 10)), Color3.new(0, 1, 0))
	spawnPart.Transparency = 1
	spawnPart.CanCollide = false

	for i, z in CHECKPOINTS do
		local isFinish = i == #CHECKPOINTS
		local cp = block(
			folder,
			if isFinish then "Finish" else `Checkpoint{i}`,
			Vector3.new(WIDTH, 20, 2),
			facingForward(Vector3.new(0, 10, z)),
			if isFinish then Color3.new(1, 1, 1) else Color3.fromRGB(0, 200, 255)
		)
		cp.Transparency = 0.7
		cp.CanCollide = false
		cp:SetAttribute("Index", i)
		cp:AddTag("Checkpoint")
	end

	folder.Parent = workspace
	return folder
end

return Track
