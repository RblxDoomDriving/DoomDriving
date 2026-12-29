--!strict
-- Escena de prueba (DOO-39): un tramo recto, un jugador de mentira que avanza a la velocidad de Config y
-- obstáculos puestos con el módulo real del juego (Obstacles). Se construye con tests/scene.project.json y no
-- forma parte del juego publicado. Cómo usarla: tests/README.md, "Escena de prueba".
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local ServerScriptService = game:GetService("ServerScriptService")

local Config = require(ReplicatedStorage.Shared.Config)
local Difficulty = require(ReplicatedStorage.Shared.Difficulty)
local FakePlayer = require(script.FakePlayer)
local Layout = require(ReplicatedStorage.Scene.Layout)
local Obstacles = require(ServerScriptService.Server.Obstacles)

local SEGMENT = "escena"
local MARGIN = 60 -- studs de carretera antes del inicio y después del final
local CAR = Vector3.new(Config.CAR_WIDTH, Config.CAR_HEIGHT, Config.CAR_LENGTH)
-- El contrato encoge las dos cajas HITBOX_INSET por cara. Aquí se le resta todo al coche, que da el mismo contacto.
local HITBOX = CAR - Vector3.one * 4 * Config.HITBOX_INSET

local function block(name: string, size: Vector3, position: Vector3, color: Color3, parent: Instance): Part
	local part = Instance.new("Part")
	part.Name = name
	part.Anchored = true
	part.CanCollide = false
	part.Size = size
	part.Position = position
	part.Color = color
	part.TopSurface = Enum.SurfaceType.Smooth
	part.BottomSurface = Enum.SurfaceType.Smooth
	part.Parent = parent
	return part
end

local function buildRoad()
	local folder = Instance.new("Folder")
	folder.Name = "SceneRoad"
	local length, middle = Layout.LENGTH + 2 * MARGIN, Layout.LENGTH / 2
	local function strip(name: string, x: number, width: number, top: number, color: Color3)
		block(name, Vector3.new(width, 1, length), Vector3.new(x, top - 0.5, middle), color, folder)
	end
	strip("Ground", 0, 600, 0, Color3.fromRGB(70, 95, 60))
	strip("Road", 0, Config.ROAD_WIDTH, Config.ROAD_Y, Color3.fromRGB(45, 45, 50))
	for lane = 1, Config.LANE_COUNT - 1 do
		local x = (Config.LANE_X[lane] + Config.LANE_X[lane + 1]) / 2
		strip("LaneMark", x, 0.4, Config.ROAD_Y + 0.05, Color3.fromRGB(240, 240, 240))
	end
	-- Rayas cruzadas cada 50 studs: sin ellas no se nota el avance ni se calculan distancias a ojo.
	for z = 0, Layout.LENGTH, 50 do
		local size = Vector3.new(Config.ROAD_WIDTH, 1, 1)
		block("Distance", size, Vector3.new(0, Config.ROAD_Y - 0.47, z), Color3.fromRGB(110, 110, 120), folder)
	end
	folder.Parent = workspace
end

local hits: { [string]: boolean } = {} -- obstáculos ya tocados en esta vuelta

local function placeLayout()
	Obstacles.destroy()
	Obstacles.init()
	for _, o in Layout.obstacles do
		Obstacles.spawn(o.kind, o.lane, o.z, SEGMENT)
	end
	table.clear(hits)
end

buildRoad()
placeLayout() -- crea Workspace.World si falta

local player = FakePlayer.new({
	length = Layout.LENGTH,
	laneCount = Config.LANE_COUNT,
	startLane = Config.LANE_START,
	speedAt = function(distance)
		return (Difficulty.at(distance, Config))
	end,
})

-- Caja de choque del jugador. Lane y Paused se pueden cambiar a mano en Propiedades; el resto solo informa.
local root = block("FakePlayer", CAR, Vector3.zero, Color3.new(1, 0, 0), workspace.World)
root.Transparency = 1 -- el coche que se ve lo dibuja el cliente, para que no vaya a tirones
root:SetAttribute("Lane", Config.LANE_START)
root:SetAttribute("Paused", false)
root:SetAttribute("Hits", 0)
root:SetAttribute("LastHit", "")

-- Contacto de cajas para ver el resultado en la escena. No es la detección del juego (Collision y NearMiss).
local function reportHits()
	for _, part in workspace:GetPartBoundsInBox(root.CFrame, HITBOX) do
		local id = part:GetAttribute("ObstacleId")
		if part:HasTag("Obstacle") and typeof(id) == "string" and not hits[id] then
			hits[id] = true
			local text = `{part:GetAttribute("Kind")} en el carril {part:GetAttribute("Lane")}`
			root:SetAttribute("LastHit", text)
			root:SetAttribute("Hits", (root:GetAttribute("Hits") :: number) + 1)
			print(`[Escena] Choque con {text}, z = {math.round(part.Position.Z)} ({id})`)
		end
	end
end

local lap = 0
RunService.Heartbeat:Connect(function(dt)
	player.setLane(root:GetAttribute("Lane"))
	if not root:GetAttribute("Paused") then
		player.step(dt)
	end
	local state = player.state()
	if state.lap ~= lap then
		lap = state.lap
		table.clear(hits) -- cada vuelta vuelve a contar los mismos obstáculos
	end
	root.CFrame = CFrame.new(Config.LANE_X[state.lane], Config.ROAD_Y + CAR.Y / 2, state.z)
	Obstacles.step(dt) -- también en pausa: así se mira un cruce con el jugador parado
	root:SetAttribute("Lane", state.lane)
	root:SetAttribute("Speed", state.speed)
	root:SetAttribute("Distance", state.distance)
	reportHits()
end)

-- Lo que piden los botones del cliente.
local commands: { [string]: (any, any) -> () } = {
	Lane = function(step)
		root:SetAttribute("Lane", if step == -1 then player.state().lane - 1 else player.state().lane + 1)
	end,
	Put = function(kind, lane)
		if table.find(Layout.KINDS, kind) and Config.LANE_X[lane] then
			Obstacles.spawn(kind, lane, (player.state().z + Layout.AHEAD) % Layout.LENGTH, SEGMENT)
		end
	end,
	-- side: 1 cruza de izquierda a derecha y -1 al revés.
	Cross = function(kind, side)
		if table.find(Layout.CROSSERS, kind) then
			local left, right = 0, Config.LANE_COUNT + 1
			local from, to = left, right
			if side == -1 then
				from, to = right, left
			end
			Obstacles.cross(kind, from, to, (player.state().z + Layout.CROSS_AHEAD) % Layout.LENGTH, SEGMENT)
		end
	end,
	Clear = function()
		Obstacles.destroy()
		Obstacles.init()
	end,
	Pause = function()
		root:SetAttribute("Paused", not root:GetAttribute("Paused"))
	end,
	Restart = function()
		player.reset()
		root:SetAttribute("Lane", player.state().lane)
		root:SetAttribute("Hits", 0)
		root:SetAttribute("LastHit", "")
		placeLayout()
	end,
};
(ReplicatedStorage.Scene.Command :: RemoteEvent).OnServerEvent:Connect(function(_, name, a, b)
	local run = if typeof(name) == "string" then commands[name] else nil
	if run then
		run(a, b)
	end
end)
