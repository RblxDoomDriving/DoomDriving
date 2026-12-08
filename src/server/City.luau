--!strict
-- Ciudad generada por código (ligera, para que vaya en móvil): calles en cuadrícula, manzanas con edificios
-- iluminados, semáforos, farolas, pasos de cebra y un muro en el borde.
-- Devuelve el trazado que usan el tráfico y la partida.
local Lighting = game:GetService("Lighting")
local PhysicsService = game:GetService("PhysicsService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)

local City = {}

export type Lane = {
	dir: Vector3,
	right: Vector3,
	start: Vector3,
	length: number,
	stops: { number }, -- distancia (desde start) de cada línea de stop, en orden
	isX: boolean,
}
export type Crossing = { a: Vector3, b: Vector3, roadIsX: boolean }
export type Light = { part: BasePart, isX: boolean }
export type Layout = {
	lanes: { Lane },
	crossings: { Crossing },
	lights: { Light },
	spawns: { CFrame },
	groundY: number,
}

City.GROUND_Y = 0.2 -- 0.2 por encima del Baseplate para que no parpadee
City.SIDEWALK_Y = 0.6

local PITCH = Config.BLOCK + Config.ROAD
local HALF = (Config.GRID - 1) / 2 * PITCH -- centro de la última calle
local EDGE = HALF + Config.ROAD / 2 + Config.BLOCK -- borde exterior de la última fila de manzanas
local LENGTH = 2 * (EDGE + 20) -- las calles atraviesan el muro del borde (los coches entran y salen por él)

local BUILDING_COLORS = {
	Color3.fromRGB(46, 52, 64),
	Color3.fromRGB(60, 72, 96),
	Color3.fromRGB(88, 62, 70),
	Color3.fromRGB(40, 70, 80),
	Color3.fromRGB(110, 100, 90),
	Color3.fromRGB(30, 32, 40),
}
local BILLBOARD_COLORS = {
	Color3.fromRGB(255, 60, 160),
	Color3.fromRGB(60, 220, 255),
	Color3.fromRGB(255, 200, 40),
	Color3.fromRGB(140, 90, 255),
}
local WINDOW_COLORS = {
	Color3.fromRGB(255, 214, 140),
	Color3.fromRGB(120, 220, 255),
	Color3.fromRGB(255, 120, 200),
	Color3.fromRGB(255, 240, 200),
}

local function part(parent: Instance, name: string, size: Vector3, cf: CFrame, color: Color3): Part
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

-- Pieza decorativa: no choca, no se toca, no proyecta sombra.
local function deco(parent: Instance, name: string, size: Vector3, cf: CFrame, color: Color3): Part
	local p = part(parent, name, size, cf, color)
	p.CanCollide = false
	p.CanTouch = false
	p.CanQuery = false
	p.CastShadow = false
	return p
end

local function roadCenters(): { number }
	local list = {}
	for i = 0, Config.GRID - 1 do
		table.insert(list, -HALF + i * PITCH)
	end
	return list
end

local function building(parent: Instance, rng: Random, x: number, z: number, w: number, d: number, h: number)
	local b = part(
		parent,
		"Building",
		Vector3.new(w, h, d),
		CFrame.new(x, City.SIDEWALK_Y + h / 2, z),
		BUILDING_COLORS[rng:NextInteger(1, #BUILDING_COLORS)]
	)
	b.Material = if rng:NextNumber() < 0.3 then Enum.Material.Glass else Enum.Material.Concrete
	b:AddTag("Solid")
	-- Plantas iluminadas: un anillo de neón un pelo más grande que el edificio por cada planta.
	local windows = WINDOW_COLORS[rng:NextInteger(1, #WINDOW_COLORS)]
	for y = 10, h - 8, 24 do -- pocas bandas: cada pieza cuenta en móvil
		local band =
			deco(parent, "Windows", Vector3.new(w + 0.3, 3, d + 0.3), CFrame.new(x, City.SIDEWALK_Y + y, z), windows)
		band.Material = Enum.Material.Neon
		band.Transparency = rng:NextNumber(0.15, 0.6)
	end
	-- Algunos edificios con un cartel luminoso arriba (un solo bloque de neón: barato en móvil)
	if rng:NextNumber() < 0.3 then
		local sign = deco(
			parent,
			"Billboard",
			Vector3.new(w * 0.7, 9, 1),
			CFrame.new(x, City.SIDEWALK_Y + h + 6, z + d / 2 - 1),
			BILLBOARD_COLORS[rng:NextInteger(1, #BILLBOARD_COLORS)]
		)
		sign.Material = Enum.Material.Neon
	end
	deco(
		parent,
		"Roof",
		Vector3.new(w * 0.4, 4, d * 0.4),
		CFrame.new(x, City.SIDEWALK_Y + h + 2, z),
		Color3.fromRGB(70, 70, 80)
	)
end

local function block(parent: Instance, rng: Random, cx: number, cz: number, outer: boolean)
	local sidewalk = part(
		parent,
		"Sidewalk",
		Vector3.new(Config.BLOCK, City.SIDEWALK_Y - City.GROUND_Y, Config.BLOCK),
		CFrame.new(cx, (City.SIDEWALK_Y + City.GROUND_Y) / 2, cz),
		Color3.fromRGB(150, 150, 160)
	)
	sidewalk.Material = Enum.Material.Concrete

	local inner = Config.BLOCK - 16 -- 8 studs de acera alrededor
	local centrality = 1 - math.clamp(Vector2.new(cx, cz).Magnitude / EDGE, 0, 1)
	local function height(): number
		return rng:NextInteger(30, 60) + centrality * 170 * rng:NextNumber(0.4, 1)
	end
	-- Árboles a mitad de cada acera (no en las esquinas: ahí cruzan los peatones)
	if not outer then
		local edge = Config.BLOCK / 2 - 4
		for _, offset in
			{ Vector3.new(edge, 0, 0), Vector3.new(-edge, 0, 0), Vector3.new(0, 0, edge), Vector3.new(0, 0, -edge) }
		do
			local base = Vector3.new(cx, City.SIDEWALK_Y, cz) + offset
			local trunk = part(
				parent,
				"Trunk",
				Vector3.new(1.2, 8, 1.2),
				CFrame.new(base + Vector3.new(0, 4, 0)),
				Color3.fromRGB(70, 45, 30)
			)
			trunk:AddTag("Solid")
			local crown = deco(
				parent,
				"Crown",
				Vector3.new(9, 9, 9),
				CFrame.new(base + Vector3.new(0, 10, 0)),
				Color3.fromRGB(40, 120, 70)
			)
			crown.Shape = Enum.PartType.Ball
			crown.Material = Enum.Material.Grass
		end
	end
	if outer or rng:NextNumber() < 0.3 then
		building(parent, rng, cx, cz, inner, inner, if outer then height() + 60 else height())
	else
		local lot = (inner - 6) / 2
		for _, ox in { -1, 1 } do
			for _, oz in { -1, 1 } do
				building(parent, rng, cx + ox * (lot + 6) / 2, cz + oz * (lot + 6) / 2, lot, lot, height())
			end
		end
	end
end

local function trafficPole(parent: Instance, x: number, z: number, lights: { Light }, withLamp: boolean)
	local pole = part(
		parent,
		"Pole",
		Vector3.new(0.8, 16, 0.8),
		CFrame.new(x, City.SIDEWALK_Y + 8, z),
		Color3.new(0.1, 0.1, 0.12)
	)
	pole:AddTag("Solid")
	-- Un foco por eje: el de arriba lo ve el tráfico en X, el de abajo el tráfico en Z.
	for i, isX in { true, false } do
		local head = deco(
			parent,
			"Signal",
			Vector3.new(1.6, 1.6, 1.6),
			CFrame.new(x, City.SIDEWALK_Y + 16 - i * 2, z),
			Color3.new(1, 0, 0)
		)
		head.Material = Enum.Material.Neon
		table.insert(lights, { part = head, isX = isX })
	end
	if withLamp then
		local lamp = deco(
			parent,
			"Lamp",
			Vector3.new(3, 0.6, 3),
			CFrame.new(x, City.SIDEWALK_Y + 17, z),
			Color3.fromRGB(255, 220, 160)
		)
		lamp.Material = Enum.Material.Neon
		local light = Instance.new("PointLight")
		light.Range = 55
		light.Brightness = 2
		light.Color = Color3.fromRGB(255, 210, 150)
		light.Parent = lamp
	end
end

local function crosswalk(parent: Instance, c: Crossing)
	local mid = (c.a + c.b) / 2
	local across = (c.b - c.a).Unit
	for k = -Config.ROAD / 2 + 3, Config.ROAD / 2 - 3, 5 do
		local pos = Vector3.new(mid.X, City.GROUND_Y + 0.03, mid.Z) + across * k
		local size = if c.roadIsX then Vector3.new(8, 0.05, 2.5) else Vector3.new(2.5, 0.05, 8)
		deco(parent, "Zebra", size, CFrame.new(pos), Color3.new(0.95, 0.95, 0.95))
	end
end

local function setupCollisionGroups()
	for _, name in { "NpcCar", "Ped", "CityEdge" } do
		pcall(PhysicsService.RegisterCollisionGroup, PhysicsService, name)
	end
	-- El tráfico pasa a través de los otros coches NPC, de los peatones y del muro del borde (túneles).
	PhysicsService:CollisionGroupSetCollidable("NpcCar", "NpcCar", false)
	PhysicsService:CollisionGroupSetCollidable("NpcCar", "Ped", false)
	PhysicsService:CollisionGroupSetCollidable("NpcCar", "CityEdge", false)
end

-- Dirección legible de un punto (para los pedidos): "Av. 3 · Calle 2". Avenidas = calles en Z (x fija),
-- calles = en X (z fija); se nombra la avenida más cercana y la manzana en la que está.
function City.address(pos: Vector3): string
	local avenue = math.clamp(math.round((pos.X + HALF) / PITCH) + 1, 1, Config.GRID)
	local street = math.clamp(math.floor((pos.Z + HALF) / PITCH) + 1, 1, Config.GRID - 1)
	return `Av. {avenue} · Calle {street}`
end

function City.setLighting()
	Lighting.ClockTime = 19.3
	Lighting.Brightness = 2
	Lighting.Ambient = Color3.fromRGB(70, 70, 100)
	Lighting.OutdoorAmbient = Color3.fromRGB(120, 110, 150)
	Lighting.ExposureCompensation = 0.3
	local atmosphere = Lighting:FindFirstChildOfClass("Atmosphere") or Instance.new("Atmosphere")
	atmosphere.Density = 0.32
	atmosphere.Color = Color3.fromRGB(200, 170, 255)
	atmosphere.Decay = Color3.fromRGB(110, 90, 170)
	atmosphere.Glare = 0.3
	atmosphere.Haze = 1.5
	atmosphere.Parent = Lighting
	local bloom = Lighting:FindFirstChildOfClass("BloomEffect") or Instance.new("BloomEffect")
	bloom.Intensity = 0.6
	bloom.Size = 24
	bloom.Threshold = 1.4
	bloom.Parent = Lighting
	local grade = Lighting:FindFirstChild("DoomGrade") or Instance.new("ColorCorrectionEffect")
	grade.Name = "DoomGrade";
	(grade :: ColorCorrectionEffect).Saturation = 0.2;
	(grade :: ColorCorrectionEffect).Contrast = 0.1
	grade.Parent = Lighting
end

-- Barrera luminosa: el jugador ve que la calle acaba (los NPC la atraviesan).
local function barrier(parent: Instance, pos: Vector3, roadIsX: boolean, width: number)
	local size = if roadIsX then Vector3.new(1, 2, width) else Vector3.new(width, 2, 1)
	local b = part(parent, "Barrier", size, CFrame.new(pos + Vector3.new(0, 1, 0)), Color3.fromRGB(255, 120, 0))
	b.Material = Enum.Material.Neon
	b.CollisionGroup = "CityEdge"
	b:AddTag("Solid")
end

function City.build(): Layout
	setupCollisionGroups()
	local rng = Random.new(Config.CITY_SEED)
	local folder = Instance.new("Folder")
	folder.Name = "City"
	local centers = roadCenters()
	local layout: Layout = { lanes = {}, crossings = {}, lights = {}, spawns = {}, groundY = City.GROUND_Y }

	-- Asfalto de toda la ciudad
	local ground = part(
		folder,
		"Ground",
		Vector3.new(2 * EDGE + 80, 1, 2 * EDGE + 80),
		CFrame.new(0, City.GROUND_Y - 0.5, 0),
		Color3.fromRGB(38, 38, 44)
	)
	ground.Material = Enum.Material.Asphalt

	-- Manzanas: entre calles y una fila exterior que tapa el borde
	for j = 0, Config.GRID do
		for k = 0, Config.GRID do
			local cx = -HALF - PITCH / 2 + j * PITCH
			local cz = -HALF - PITCH / 2 + k * PITCH
			block(folder, rng, cx, cz, j == 0 or k == 0 or j == Config.GRID or k == Config.GRID)
		end
	end

	-- Calles: marcas viales y carriles
	for _, c in centers do
		for _, isX in { true, false } do
			local axis = if isX then Vector3.xAxis else Vector3.zAxis
			local across = if isX then Vector3.zAxis else Vector3.xAxis
			local lineSize = if isX then Vector3.new(LENGTH, 0.05, 0.6) else Vector3.new(0.6, 0.05, LENGTH)
			deco(
				folder,
				"CenterLine",
				lineSize,
				CFrame.new(across * c + Vector3.new(0, City.GROUND_Y + 0.02, 0)),
				Color3.fromRGB(255, 200, 40)
			)
			for _, side in { -1, 1 } do
				local dividerSize = if isX then Vector3.new(LENGTH, 0.05, 0.35) else Vector3.new(0.35, 0.05, LENGTH)
				deco(
					folder,
					"LaneLine",
					dividerSize,
					CFrame.new(across * (c + side * 11) + Vector3.new(0, City.GROUND_Y + 0.02, 0)),
					Color3.new(0.85, 0.85, 0.85)
				)
			end

			for _, d in { 1, -1 } do
				local dir = axis * d
				local right = dir:Cross(Vector3.yAxis) -- se circula por la derecha
				for _, offset in Config.LANE_OFFSETS do
					local start = across * c + right * offset - dir * (LENGTH / 2)
					local stops = {}
					for _, cj in centers do
						-- El centro del coche para antes del paso de cebra (18 = paso + medio coche + margen)
						table.insert(stops, (axis * cj - start):Dot(dir) - Config.ROAD / 2 - 18)
					end
					table.sort(stops)
					local lane: Lane =
						{ dir = dir, right = right, start = start, length = LENGTH, stops = stops, isX = isX }
					table.insert(layout.lanes, lane)
					-- Salidas del jugador: a mitad de cada tramo entre cruces, en calles Z
					if not isX then
						for i = 1, #stops - 1 do
							local s = (stops[i] + stops[i + 1]) / 2 + Config.ROAD / 2 + 18 -- mitad de la manzana
							local pos = start + dir * s + Vector3.new(0, City.GROUND_Y, 0)
							table.insert(layout.spawns, CFrame.lookAt(pos, pos + dir))
						end
					end
				end
			end
		end
	end

	-- Cruces: semáforos, farolas y pasos de cebra (solo donde habrá peatones)
	local candidates: { Crossing } = {}
	for _, ci in centers do
		for _, cj in centers do
			local corner = Config.ROAD / 2 + 2
			trafficPole(folder, ci + corner, cj + corner, layout.lights, true)
			trafficPole(folder, ci - corner, cj - corner, layout.lights, false)
			local reach = Config.ROAD / 2 + 4
			for _, side in { -1, 1 } do
				local zc = cj + side * (Config.ROAD / 2 + 5)
				table.insert(candidates, {
					a = Vector3.new(ci - reach, City.SIDEWALK_Y, zc),
					b = Vector3.new(ci + reach, City.SIDEWALK_Y, zc),
					roadIsX = false,
				})
				local xc = ci + side * (Config.ROAD / 2 + 5)
				table.insert(candidates, {
					a = Vector3.new(xc, City.SIDEWALK_Y, cj - reach),
					b = Vector3.new(xc, City.SIDEWALK_Y, cj + reach),
					roadIsX = true,
				})
			end
		end
	end
	for _ = 1, math.min(Config.PEDS // 2, #candidates) do
		local c = table.remove(candidates, rng:NextInteger(1, #candidates)) :: Crossing
		crosswalk(folder, c)
		table.insert(layout.crossings, c)
	end

	-- Muro del borde con "bocas de túnel" donde entran y salen los coches
	local wallLen = 2 * EDGE + 20
	for _, side in { -1, 1 } do
		for _, isX in { true, false } do
			local size = if isX then Vector3.new(4, 260, wallLen) else Vector3.new(wallLen, 260, 4)
			local pos = (if isX then Vector3.xAxis else Vector3.zAxis) * side * (EDGE + 6) + Vector3.new(0, 130, 0)
			local wall = part(folder, "EdgeWall", size, CFrame.new(pos), Color3.fromRGB(25, 25, 32))
			wall.CollisionGroup = "CityEdge"
			wall:AddTag("Solid")
			for _, c in centers do
				local mouthPos = (if isX then Vector3.zAxis else Vector3.xAxis) * c
					+ (if isX then Vector3.xAxis else Vector3.zAxis) * side * (EDGE + 3.9)
					+ Vector3.new(0, 7, 0)
				local mouthSize = if isX then Vector3.new(0.2, 14, Config.ROAD) else Vector3.new(Config.ROAD, 14, 0.2)
				deco(folder, "Tunnel", mouthSize, CFrame.new(mouthPos), Color3.new(0, 0, 0))
				local barrierPos = mouthPos - (if isX then Vector3.xAxis else Vector3.zAxis) * side * 3
				barrier(folder, Vector3.new(barrierPos.X, City.GROUND_Y, barrierPos.Z), isX, Config.ROAD)
			end
		end
	end

	folder.Parent = workspace
	return layout
end

return City
