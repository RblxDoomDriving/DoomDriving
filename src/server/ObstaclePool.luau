--!strict
-- Crea, coloca y recicla los obstáculos de la carretera. No lee Config ni el mundo: recibe las medidas
-- en `settings`, así se prueba con TestEZ (tests/specs/ObstaclePool.spec.luau). Obstacles lo conecta al juego.
-- Cada obstáculo es una Part invisible del tamaño acordado (la caja de choque) con la etiqueta "Obstacle",
-- los atributos del contrato (Kind, Lane, ObstacleId y SegmentId) y el modelo provisional dentro como piezas sin colisión.
-- Peatones, animales y objetos pueden además cruzar la carretera: Crossing calcula por dónde van.
local Crossing = require(script.Parent.Crossing)

export type Settings = {
	sizes: { [string]: Vector3 }, -- caja de cada Kind
	laneX: { number }, -- centro de cada carril
	laneWidth: number,
	roadY: number, -- altura de la superficie
	recycleBehind: number, -- studs por detrás del jugador a partir de los que se recicla
	crossing: { warning: number, speeds: { [string]: number } }, -- segundos de aviso y studs/s de los Kind que cruzan
	parent: Instance,
	nextId: (() -> number)?, -- número del siguiente ObstacleId; sin él se usa el contador de este módulo
}
export type Pool = {
	spawn: (kind: string, lane: number, z: number, segmentId: string) -> Part,
	cross: (kind: string, from: number, to: number, z: number, segmentId: string) -> Part,
	step: (dt: number) -> (),
	update: (playerZ: number) -> (),
	destroy: () -> (),
}

-- Tamaño y centro en fracciones de la caja: el modelo se adapta si cambian las medidas. El frente es +Z.
type Piece = { name: string, size: Vector3, offset: Vector3, color: Color3, wheel: boolean?, ball: boolean? }
type Placed = { part: Part, offset: CFrame }
type Obstacle = {
	root: Part,
	kind: string,
	pieces: { Placed },
	halfZ: number, -- media caja en el sentido de la marcha: lo que cruza va de lado
	warning: { Placed }, -- el «!» de encima, solo mientras avisa
	crossing: { path: Crossing.Path, elapsed: number }?, -- nil si está quieto
}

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
local YELLOW = Color3.fromRGB(255, 220, 40)
local WHITE = Color3.fromRGB(240, 240, 240)
local BROWN = Color3.fromRGB(165, 105, 55)
local DARK_BROWN = Color3.fromRGB(95, 60, 35)

-- Saltitos de lo que cruza: solo los da el modelo, la caja de choque no se mueve del suelo.
local HOP_HEIGHT = 0.6 -- studs
local HOPS_PER_SECOND = 3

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
	Pedestrian = {
		{
			name = "Body",
			size = Vector3.new(0.9, 0.34, 0.6),
			offset = Vector3.new(0, -0.03, 0),
			color = Color3.fromRGB(235, 120, 40),
		},
		{ name = "Head", size = Vector3.new(0.8, 0.32, 0.8), offset = Vector3.new(0, 0.3, 0), color = YELLOW },
		{ name = "Cap", size = Vector3.new(0.86, 0.05, 0.96), offset = Vector3.new(0, 0.475, 0), color = RED },
	},
	Dog = {
		{ name = "Body", size = Vector3.new(0.6, 0.38, 0.6), offset = Vector3.new(0, 0, -0.1), color = BROWN },
		{ name = "Head", size = Vector3.new(0.65, 0.42, 0.3), offset = Vector3.new(0, 0.26, 0.3), color = BROWN },
		{ name = "Nose", size = Vector3.new(0.35, 0.18, 0.1), offset = Vector3.new(0, 0.17, 0.45), color = BLACK },
		{
			name = "Tail",
			size = Vector3.new(0.12, 0.25, 0.08),
			offset = Vector3.new(0, 0.25, -0.42),
			color = DARK_BROWN,
		},
	},
	Cow = {
		{ name = "Body", size = Vector3.new(0.8, 0.42, 0.65), offset = Vector3.new(0, 0.02, -0.12), color = WHITE },
		{ name = "Spot", size = Vector3.new(0.84, 0.25, 0.2), offset = Vector3.new(0, 0.05, -0.25), color = BLACK },
		{ name = "Spot", size = Vector3.new(0.84, 0.2, 0.14), offset = Vector3.new(0, -0.04, 0.06), color = BLACK },
		{ name = "Head", size = Vector3.new(0.5, 0.3, 0.22), offset = Vector3.new(0, 0.28, 0.33), color = WHITE },
		{
			name = "Muzzle",
			size = Vector3.new(0.42, 0.14, 0.08),
			offset = Vector3.new(0, 0.2, 0.46),
			color = Color3.fromRGB(245, 160, 170),
		},
	},
	Ball = {
		{ name = "Ball", size = Vector3.one * 0.96, offset = Vector3.zero, color = RED, ball = true },
		{ name = "Stripe", size = Vector3.new(0.25, 1, 0), offset = Vector3.zero, color = WHITE, wheel = true },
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

-- La misma pieza a los dos lados del cuerpo: patas, orejas, cuernos, ojos.
local function addPair(design: { Piece }, name: string, size: Vector3, offset: Vector3, color: Color3)
	for _, side in { -1, 1 } do
		table.insert(design, { name = name, size = size, offset = offset * Vector3.new(side, 1, 1), color = color })
	end
end
local LEG = Vector3.new(0.2, 0.31, 0.12)
addPair(DESIGNS.Pedestrian, "Leg", Vector3.new(0.35, 0.3, 0.4), Vector3.new(0.22, -0.35, 0), GLASS)
addPair(DESIGNS.Pedestrian, "Eye", Vector3.new(0.14, 0.06, 0.04), Vector3.new(0.18, 0.32, 0.41), BLACK)
addPair(DESIGNS.Dog, "Leg", LEG, Vector3.new(0.2, -0.345, 0.12), DARK_BROWN)
addPair(DESIGNS.Dog, "Leg", LEG, Vector3.new(0.2, -0.345, -0.32), DARK_BROWN)
addPair(DESIGNS.Dog, "Ear", Vector3.new(0.12, 0.22, 0.12), Vector3.new(0.38, 0.35, 0.26), DARK_BROWN)
addPair(DESIGNS.Dog, "Eye", Vector3.new(0.12, 0.08, 0.03), Vector3.new(0.18, 0.38, 0.455), BLACK)
addPair(DESIGNS.Cow, "Leg", LEG, Vector3.new(0.28, -0.345, 0.12), BLACK)
addPair(DESIGNS.Cow, "Leg", LEG, Vector3.new(0.28, -0.345, -0.36), BLACK)
addPair(DESIGNS.Cow, "Eye", Vector3.new(0.08, 0.07, 0.03), Vector3.new(0.15, 0.35, 0.445), BLACK)
addPair(DESIGNS.Cow, "Horn", Vector3.new(0.08, 0.12, 0.05), Vector3.new(0.27, 0.43, 0.32), YELLOW)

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

-- Pieza del modelo: se ve, pero ni choca ni la detecta nadie. Solo la caja es el obstáculo.
local function newPiece(name: string, size: Vector3, color: Color3, root: Part): Part
	local part = newPart(name, size, color, root)
	part.CanCollide = false
	part.CanTouch = false
	part.CanQuery = false
	return part
end

-- Coloca la caja y todo lo que lleva encima. lift: studs que sube el modelo sin mover la caja.
-- shortcut: el servidor mueve y replica pieza a pieza; basta para unos pocos cruces a la vez. Con los modelos
-- definitivos, mover solo la caja y que el cliente dibuje lo demás.
local function place(obstacle: Obstacle, at: CFrame, lift: number)
	obstacle.root.CFrame = at
	local base = at * CFrame.new(0, lift, 0)
	for _, list in { obstacle.pieces, obstacle.warning } do
		for _, piece in list do
			piece.part.CFrame = base * piece.offset
		end
	end
end

-- Un «!» amarillo encima del obstáculo: se ve de lejos y por encima del borde de la carretera.
local function addWarning(obstacle: Obstacle)
	local top = obstacle.root.Size.Y / 2
	for _, stroke in { { height = 1, y = 1.5 }, { height = 3, y = 4.5 } } do
		local part = newPiece("Warning", Vector3.new(1, stroke.height, 1), YELLOW, obstacle.root)
		part.Material = Enum.Material.Neon
		table.insert(obstacle.warning, { part = part, offset = CFrame.new(0, top + stroke.y, 0) })
	end
end

local function removeWarning(obstacle: Obstacle)
	for _, piece in obstacle.warning do
		piece.part:Destroy()
	end
	table.clear(obstacle.warning)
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
		local part = newPiece(piece.name, pieceSize, piece.color, root)
		if piece.wheel then
			part.Shape = Enum.PartType.Cylinder -- el eje del cilindro es X
		elseif piece.ball then
			part.Shape = Enum.PartType.Ball
		end
		table.insert(pieces, { part = part, offset = CFrame.new(piece.offset * size) })
	end
	return { root = root, kind = kind, pieces = pieces, halfZ = size.Z / 2, warning = {} }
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

	-- Da de alta un obstáculo ya preparado, con identidad nueva en cada llamada.
	local function activate(obstacle: Obstacle, lane: number, at: CFrame, segmentId: string): Part
		local root = obstacle.root
		place(obstacle, at, 0)
		local id = if settings.nextId then settings.nextId() else nextLocalId()
		root:SetAttribute("Lane", lane)
		root:SetAttribute("ObstacleId", `obstacle-{id}`)
		root:SetAttribute("SegmentId", segmentId)
		root:AddTag("Obstacle")
		root.Parent = settings.parent
		table.insert(active, obstacle)
		return root
	end

	-- Coloca un obstáculo centrado en el carril y en `z`. Reutiliza uno reciclado del mismo Kind si lo hay.
	-- segmentId: tramo de la carretera al que pertenece.
	function pool.spawn(kind: string, lane: number, z: number, segmentId: string): Part
		local size = assert(settings.sizes[kind], `Tipo de obstáculo desconocido: {kind}`)
		local x = assert(settings.laneX[lane], `Carril inexistente: {lane}`)
		assert(type(segmentId) == "string" and segmentId ~= "", "Falta el tramo del obstáculo")

		local obstacle = table.remove(free[kind]) or build(kind, size)
		obstacle.halfZ = size.Z / 2
		return activate(obstacle, lane, CFrame.new(x, settings.roadY + size.Y / 2, z), segmentId)
	end

	-- Hace cruzar a un peatón, un animal o un objeto de un carril a otro en `z`. 0 es el borde izquierdo de la calzada
	-- y #laneX + 1 el derecho. Empieza avisando en el sitio; lo mueve `step`. Al llegar se queda allí hasta reciclarse.
	function pool.cross(kind: string, from: number, to: number, z: number, segmentId: string): Part
		local size = assert(settings.sizes[kind], `Tipo de obstáculo desconocido: {kind}`)
		local speed = assert(settings.crossing.speeds[kind], `{kind} no cruza la carretera`)
		local fromX, toX = Crossing.xOf(settings.laneX, from), Crossing.xOf(settings.laneX, to)
		assert(fromX ~= toX, "El cruce debe acabar en otro carril")
		assert(type(segmentId) == "string" and segmentId ~= "", "Falta el tramo del obstáculo")

		local obstacle = table.remove(free[kind]) or build(kind, size)
		obstacle.halfZ = size.X / 2
		obstacle.crossing = {
			path = {
				fromX = fromX,
				toX = toX,
				laneX = settings.laneX,
				speed = speed,
				warning = settings.crossing.warning,
			},
			elapsed = 0,
		}
		addWarning(obstacle)
		-- El frente del modelo es +Z: girado 90° mira hacia +X o hacia -X.
		local facing = CFrame.Angles(0, math.sign(toX - fromX) * math.pi / 2, 0)
		local at = CFrame.new(fromX, settings.roadY + size.Y / 2, z) * facing
		return activate(obstacle, Crossing.laneAt(settings.laneX, fromX), at, segmentId)
	end

	-- Avanza los cruces `dt` segundos. Solo cambia la X: la Z se lee de la posición real, por si el mundo se desplaza.
	function pool.step(dt: number)
		for _, obstacle in active do
			local crossing = obstacle.crossing
			if crossing then
				crossing.elapsed += dt
				local state = Crossing.at(crossing.path, crossing.elapsed)
				local lift = HOP_HEIGHT * math.abs(math.sin(crossing.elapsed * HOPS_PER_SECOND * math.pi))
				if state.phase ~= "Warning" then
					removeWarning(obstacle)
				end
				if state.phase == "Done" then
					obstacle.crossing = nil
					lift = 0
				end
				local at = obstacle.root.CFrame
				place(obstacle, at.Rotation + Vector3.new(state.x, at.Position.Y, at.Position.Z), lift)
				obstacle.root:SetAttribute("Lane", state.lane)
			end
		end
	end

	-- Retira los que ya quedaron enteros a más de `recycleBehind` por detrás del jugador (que avanza hacia +Z).
	-- Lee la posición real de cada uno: así no se rompe si el mundo se desplaza hacia el origen.
	function pool.update(playerZ: number)
		local limit = playerZ - settings.recycleBehind
		for i = #active, 1, -1 do
			local obstacle = active[i]
			local front = obstacle.root.CFrame.Position.Z + obstacle.halfZ
			if front < limit then
				table.remove(active, i)
				-- Sin etiqueta ni referencias antes de guardarlo: nadie debe tratarlo como un obstáculo vivo.
				obstacle.root:RemoveTag("Obstacle")
				for _, name in { "Lane", "ObstacleId", "SegmentId" } do
					obstacle.root:SetAttribute(name, nil)
				end
				obstacle.root.Parent = nil
				obstacle.crossing = nil
				removeWarning(obstacle)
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
