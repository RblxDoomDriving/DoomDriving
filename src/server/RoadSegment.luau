--!strict
-- Construye un tramo de carretera con su propio suelo, bordes y marcas de carril (docs/contratos.md,
-- "Entorno de la carretera"). No lee Config ni el mundo: recibe las medidas en `config`, así se prueba con
-- TestEZ (tests/specs/RoadSegment.spec.luau). Road decidirá cuándo crear y reciclar cada tramo.
export type Measures = {
	ROAD_WIDTH: number,
	ROAD_Y: number, -- altura de la superficie de la calzada
	LANE_X: { number }, -- centro de cada carril
	SEGMENT_LENGTH: number,
}
export type Surface = { color: Color3, material: Enum.Material }
export type Theme = { road: Surface, ground: Surface, edge: Surface, mark: Surface }

local RoadSegment = {}

-- Un tema solo cambia el aspecto. Las variantes (ciudad, desierto…) se añaden aquí sin tocar las medidas.
RoadSegment.THEMES = table.freeze({
	default = table.freeze({
		road = { color = Color3.fromRGB(45, 45, 50), material = Enum.Material.Asphalt },
		ground = { color = Color3.fromRGB(70, 95, 60), material = Enum.Material.Grass },
		edge = { color = Color3.fromRGB(215, 215, 215), material = Enum.Material.Concrete },
		mark = { color = Color3.fromRGB(240, 240, 240), material = Enum.Material.SmoothPlastic },
	}),
})

local GROUND_MARGIN = 400 -- studs de suelo a cada lado: lo que alcanza la niebla (FogEnd en default.project.json)
local THICKNESS = 1 -- grosor de la calzada y del suelo
local EDGE = Vector3.new(2, 4, 0) -- ancho y alto del borde; el largo es el del tramo
local MARK = Vector3.new(0.5, 0.1, 6) -- cada trazo de la línea discontinua
local MARK_STEP = 12 -- un trazo cada tantos studs; divide a SEGMENT_LENGTH para que el ritmo siga entre tramos

local function block(parent: Instance, name: string, size: Vector3, position: Vector3, surface: Surface): Part
	local part = Instance.new("Part")
	part.Name = name
	part.Anchored = true
	part.Size = size
	part.CFrame = CFrame.new(position)
	part.Color = surface.color
	part.Material = surface.material
	part.TopSurface = Enum.SurfaceType.Smooth
	part.BottomSurface = Enum.SurfaceType.Smooth
	part.Parent = parent
	return part
end

-- Tramo que ocupa en Z el intervalo [startZ, startZ + SEGMENT_LENGTH), centrado en X = 0.
function RoadSegment.build(config: Measures, parent: Instance, startZ: number, segmentId: string, theme: Theme?): Model
	local look = theme or RoadSegment.THEMES.default
	local width, length, top = config.ROAD_WIDTH, config.SEGMENT_LENGTH, config.ROAD_Y
	local z = startZ + length / 2

	local segment = Instance.new("Model")
	segment.Name = "Segment"
	segment:SetAttribute("SegmentId", segmentId)

	-- El suelo queda en Y = 0, por debajo de la calzada, para que las dos superficies no parpadeen.
	block(
		segment,
		"Ground",
		Vector3.new(width + 2 * GROUND_MARGIN, THICKNESS, length),
		Vector3.new(0, -THICKNESS / 2, z),
		look.ground
	)
	block(segment, "Road", Vector3.new(width, THICKNESS, length), Vector3.new(0, top - THICKNESS / 2, z), look.road)
	for _, side in { -1, 1 } do
		block(
			segment,
			"Edge",
			Vector3.new(EDGE.X, EDGE.Y, length),
			Vector3.new(side * (width + EDGE.X) / 2, EDGE.Y / 2, z),
			look.edge
		)
	end

	-- Línea discontinua en la frontera entre cada dos carriles vecinos.
	for lane = 1, #config.LANE_X - 1 do
		local x = (config.LANE_X[lane] + config.LANE_X[lane + 1]) / 2
		for offset = MARK_STEP / 2, length - MARK.Z / 2, MARK_STEP do
			block(segment, "LaneMark", MARK, Vector3.new(x, top, startZ + offset), look.mark).CanCollide = false
		end
	end

	segment.Parent = parent
	return segment
end

return RoadSegment
