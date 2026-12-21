--!strict
-- Crea, coloca y recicla los obstáculos de la carretera. No lee Config ni el mundo: recibe las medidas
-- en `settings`, así se prueba con TestEZ (tests/specs/ObstaclePool.spec.luau). Obstacles lo conecta al juego.
-- Cada obstáculo es una Part invisible del tamaño acordado (la caja de choque) con la etiqueta "Obstacle",
-- los atributos del contrato (Kind, Lane, ObstacleId y SegmentId) y el modelo provisional dentro como piezas sin colisión.
export type Settings = {
	sizes: { [string]: Vector3 }, -- caja de cada Kind
	laneX: { number }, -- centro de cada carril
	laneWidth: number,
	roadY: number, -- altura de la superficie
	recycleBehind: number, -- studs por detrás del jugador a partir de los que se recicla
	parent: Instance,
	nextId: (() -> number)?, -- número del siguiente ObstacleId; sin él se usa el contador de este módulo
}
export type Pool = {
	spawn: (kind: string, lane: number, z: number, segmentId: string) -> Part,
	update: (playerZ: number) -> (),
	destroy: () -> (),
}

-- Tamaño y centro en fracciones de la caja: el modelo se adapta si cambian las medidas. El frente es +Z.
type Piece = { name: string, size: Vector3, offset: Vector3, color: Color3, wheel: boolean? }
type Obstacle = { root: Part, kind: string, pieces: { { part: Part, offset: CFrame } } }

local ObstaclePool = {}

-- Identidades entregadas en este servidor: no se repiten ni al reciclar ni al crear otro pool.
local lastId = 0
local function nextLocalId(): number
	lastId += 1
	return lastId
end

local BLACK = Color3.fromRGB(25, 25, 25)
local GLASS = Color3.fromRGB(20, 26, 40)
local RED = Color3.fromRGB(255, 40, 40)

-- shortcut: modelos provisionales de bloques; se sustituyen por los definitivos sin tocar el resto.
local DESIGNS: { [string]: { Piece } } = {
	Car = {
		{
			name = "Body",
			size = Vector3.new(0.96, 0.42, 0.98),
			offset = Vector3.new(0, -0.14, 0.01),
			color = Color3.fromRGB(40, 90, 200),
		},
		{ name = "Cabin", size = Vector3.new(0.8, 0.43, 0.5), offset = Vector3.new(0, 0.285, -0.05), color = GLASS },
		{ name = "LightL", size = Vector3.new(0.2, 0.1, 0.02), offset = Vector3.new(0.35, 0, -0.49), color = RED },
		{ name = "LightR", size = Vector3.new(0.2, 0.1, 0.02), offset = Vector3.new(-0.35, 0, -0.49), color = RED },
	},
	Truck = {
		{
			name = "Trailer",
			size = Vector3.new(1, 0.86, 0.74),
			offset = Vector3.new(0, 0.07, -0.12),
			color = Color3.fromRGB(225, 225, 230),
		},
		{
			name = "Cab",
			size = Vector3.new(0.9, 0.65, 0.22),
			offset = Vector3.new(0, -0.05, 0.38),
			color = Color3.fromRGB(200, 90, 30),
		},
		{ name = "Base", size = Vector3.new(0.7, 0.1, 0.96), offset = Vector3.new(0, -0.38, 0), color = BLACK },
		{
			name = "LightL",
			size = Vector3.new(0.15, 0.05, 0.01),
			offset = Vector3.new(0.38, -0.3, -0.495),
			color = RED,
		},
		{
			name = "LightR",
			size = Vector3.new(0.15, 0.05, 0.01),
			offset = Vector3.new(-0.38, -0.3, -0.495),
			color = RED,
		},
	},
}

-- Cuatro ruedas apoyadas en el suelo; `height` es su diámetro en fracción de la altura de la caja.
local function addWheels(design: { Piece }, height: number, axleZ: number)
	for _, x in { -1, 1 } do
		for _, z in { -axleZ, axleZ } do
			table.insert(design, {
				name = "Wheel",
				size = Vector3.new(0.12, height, 0),
				offset = Vector3.new(x * 0.44, height / 2 - 0.5, z),
				color = BLACK,
				wheel = true,
			})
		end
	end
end
addWheels(DESIGNS.Car, 0.4, 0.32)
addWheels(DESIGNS.Truck, 0.25, 0.36)

local function newPart(name: string, size: Vector3, color: Color3, parent: Instance?): Part
	local part = Instance.new("Part")
	part.Name = name
	part.Anchored = true
	part.Size = size
	part.Color = color
	part.TopSurface = Enum.SurfaceType.Smooth
	part.BottomSurface = Enum.SurfaceType.Smooth
	part.Parent = parent
	return part
end

local function build(kind: string, size: Vector3): Obstacle
	local root = newPart(kind, size, BLACK, nil)
	root.Transparency = 1
	root.CanCollide = true
	root:SetAttribute("Kind", kind)

	local pieces = {}
	for _, piece in DESIGNS[kind] do
		local pieceSize = piece.size * size
		if piece.wheel then
			pieceSize = Vector3.new(pieceSize.X, pieceSize.Y, pieceSize.Y) -- redonda: largo = alto
		end
		local part = newPart(piece.name, pieceSize, piece.color, root)
		part.CanCollide = false
		part.CanTouch = false
		part.CanQuery = false
		if piece.wheel then
			part.Shape = Enum.PartType.Cylinder -- el eje del cilindro es X
		end
		table.insert(pieces, { part = part, offset = CFrame.new(piece.offset * size) })
	end
	return { root = root, kind = kind, pieces = pieces }
end

function ObstaclePool.new(settings: Settings): Pool
	for kind, size in settings.sizes do
		assert(DESIGNS[kind], `Obstáculo sin modelo: {kind}`)
		assert(size.X <= settings.laneWidth, `{kind} no cabe en un carril de {settings.laneWidth} studs`)
	end

	local active: { Obstacle } = {}
	local free: { [string]: { Obstacle } } = {}
	for kind in settings.sizes do
		free[kind] = {}
	end

	local pool = {}

	-- Coloca un obstáculo centrado en el carril y en `z`. Reutiliza uno reciclado del mismo Kind si lo hay.
	-- segmentId: tramo de la carretera al que pertenece. ObstacleId es nuevo en cada llamada.
	function pool.spawn(kind: string, lane: number, z: number, segmentId: string): Part
		local size = assert(settings.sizes[kind], `Tipo de obstáculo desconocido: {kind}`)
		local x = assert(settings.laneX[lane], `Carril inexistente: {lane}`)
		assert(type(segmentId) == "string" and segmentId ~= "", "Falta el tramo del obstáculo")

		local obstacle = table.remove(free[kind]) or build(kind, size)
		local root = obstacle.root
		local at = CFrame.new(x, settings.roadY + size.Y / 2, z)
		root.CFrame = at
		for _, piece in obstacle.pieces do
			piece.part.CFrame = at * piece.offset
		end
		local id = if settings.nextId then settings.nextId() else nextLocalId()
		root:SetAttribute("Lane", lane)
		root:SetAttribute("ObstacleId", `obstacle-{id}`)
		root:SetAttribute("SegmentId", segmentId)
		root:AddTag("Obstacle")
		root.Parent = settings.parent
		table.insert(active, obstacle)
		return root
	end

	-- Retira los que ya quedaron enteros a más de `recycleBehind` por detrás del jugador (que avanza hacia +Z).
	-- Lee la posición real de cada uno: así no se rompe si el mundo se desplaza hacia el origen.
	function pool.update(playerZ: number)
		local limit = playerZ - settings.recycleBehind
		for i = #active, 1, -1 do
			local obstacle = active[i]
			local front = obstacle.root.CFrame.Position.Z + obstacle.root.Size.Z / 2
			if front < limit then
				table.remove(active, i)
				-- Sin etiqueta ni referencias antes de guardarlo: nadie debe tratarlo como un obstáculo vivo.
				obstacle.root:RemoveTag("Obstacle")
				for _, name in { "Lane", "ObstacleId", "SegmentId" } do
					obstacle.root:SetAttribute(name, nil)
				end
				obstacle.root.Parent = nil
				table.insert(free[obstacle.kind], obstacle)
			end
		end
	end

	function pool.destroy()
		for _, obstacle in active do
			obstacle.root:Destroy()
		end
		table.clear(active)
		for _, list in free do
			for _, obstacle in list do
				obstacle.root:Destroy()
			end
			table.clear(list)
		end
	end

	return pool
end

return ObstaclePool
