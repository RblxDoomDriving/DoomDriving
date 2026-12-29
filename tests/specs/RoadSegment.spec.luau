local Source = script.Parent.Parent.Source

local EPSILON = 1e-3

local function config()
	return require(Source.Config)
end

-- Config con algunas medidas cambiadas, para probar que el tramo las lee y no las copia.
local function measures(overrides)
	local copy = table.clone(config())
	for key, value in overrides or {} do
		copy[key] = value
	end
	return copy
end

local function build(startZ, theme, overrides)
	local parent = Instance.new("Folder")
	local segment = require(Source.RoadSegment).build(measures(overrides), parent, startZ or 0, "tramo-1", theme)
	return segment, parent
end

local function named(segment, name)
	local parts = {}
	for _, child in segment:GetChildren() do
		if child.Name == name then
			table.insert(parts, child)
		end
	end
	return parts
end

-- Caras de una pieza sin girar: mínimo y máximo en cada eje.
local function bounds(part)
	local half = part.Size / 2
	return part.CFrame.Position - half, part.CFrame.Position + half
end

local function near(a, b)
	return math.abs(a - b) < EPSILON
end

-- selene: allow(undefined_variable)
return function()
	describe("RoadSegment", function()
		it("la calzada mide lo que dice Config y su superficie está en ROAD_Y", function()
			local Config = config()
			local segment = build(240)
			local roads = named(segment, "Road")
			expect(#roads).to.equal(1)
			local low, high = bounds(roads[1])
			expect(roads[1].Size.X).to.equal(Config.ROAD_WIDTH)
			expect(roads[1].Size.Z).to.equal(Config.SEGMENT_LENGTH)
			expect(near(roads[1].CFrame.Position.X, 0)).to.equal(true)
			expect(near(high.Y, Config.ROAD_Y)).to.equal(true)
			expect(near(low.Z, 240)).to.equal(true)
			expect(near(high.Z, 240 + Config.SEGMENT_LENGTH)).to.equal(true)
		end)

		it("el primer tramo cubre el origen", function()
			local segment = build(0)
			for _, name in { "Road", "Ground" } do
				local low, high = bounds(named(segment, name)[1])
				expect(low.X < 0 and high.X > 0).to.equal(true)
				expect(low.Z <= 0 and high.Z > 0).to.equal(true)
			end
		end)

		it("trae su propio suelo, más ancho que la calzada y por debajo de ella", function()
			local Config = config()
			local segment = build(120)
			local grounds = named(segment, "Ground")
			expect(#grounds).to.equal(1)
			local low, high = bounds(grounds[1])
			expect(grounds[1].Size.X > Config.ROAD_WIDTH).to.equal(true)
			expect(near(grounds[1].CFrame.Position.X, 0)).to.equal(true)
			expect(near(grounds[1].Size.Z, Config.SEGMENT_LENGTH)).to.equal(true)
			expect(near(low.Z, 120)).to.equal(true)
			expect(high.Y < Config.ROAD_Y).to.equal(true)
			expect(high.Y >= 0).to.equal(true)
		end)

		it("tiene un borde a cada lado, pegado a la calzada y de todo el largo", function()
			local Config = config()
			local segment = build(0)
			local edges = named(segment, "Edge")
			expect(#edges).to.equal(2)
			local sides = {}
			for _, edge in edges do
				local low, high = bounds(edge)
				local inner = math.min(math.abs(low.X), math.abs(high.X))
				expect(near(inner, Config.ROAD_WIDTH / 2)).to.equal(true)
				expect(near(edge.Size.Z, Config.SEGMENT_LENGTH)).to.equal(true)
				expect(near(low.Z, 0)).to.equal(true)
				expect(high.Y > Config.ROAD_Y).to.equal(true)
				expect(edge.CanCollide).to.equal(true)
				sides[if edge.CFrame.Position.X > 0 then "left" else "right"] = true
			end
			expect(sides.left and sides.right).to.equal(true)
		end)

		it("pinta las marcas entre carriles, sin colisión y dentro del tramo", function()
			local Config = config()
			local segment = build(360)
			local marks = named(segment, "LaneMark")
			local lines = {}
			for _, mark in marks do
				local low, high = bounds(mark)
				expect(low.Z >= 360 - EPSILON and high.Z <= 360 + Config.SEGMENT_LENGTH + EPSILON).to.equal(true)
				expect(high.Y > Config.ROAD_Y).to.equal(true)
				expect(mark.CanCollide).to.equal(false)
				lines[mark.CFrame.Position.X] = true
			end
			-- Una línea en cada frontera entre dos carriles vecinos.
			for lane = 1, Config.LANE_COUNT - 1 do
				local x = (Config.LANE_X[lane] + Config.LANE_X[lane + 1]) / 2
				expect(lines[x]).to.equal(true)
				lines[x] = nil
			end
			expect(next(lines)).to.equal(nil)
			expect(#marks >= Config.LANE_COUNT - 1).to.equal(true)
		end)

		it("dos tramos seguidos encajan sin hueco ni solape y las marcas siguen el mismo ritmo", function()
			local Config = config()
			local first, second = build(0), build(Config.SEGMENT_LENGTH)
			local _, firstEnd = bounds(named(first, "Road")[1])
			local secondStart = bounds(named(second, "Road")[1])
			expect(near(firstEnd.Z, secondStart.Z)).to.equal(true)
			local a, b = named(first, "LaneMark"), named(second, "LaneMark")
			expect(#a).to.equal(#b)
			for i, mark in a do
				expect(near(b[i].CFrame.Position.Z - mark.CFrame.Position.Z, Config.SEGMENT_LENGTH)).to.equal(true)
			end
		end)

		it("todas las piezas están ancladas y el tramo lleva su SegmentId", function()
			local segment, parent = build(0)
			expect(segment.Parent).to.equal(parent)
			expect(segment:GetAttribute("SegmentId")).to.equal("tramo-1")
			local children = segment:GetChildren()
			expect(#children > 0).to.equal(true)
			for _, part in children do
				expect(part.Anchored).to.equal(true)
			end
		end)

		it("un tema cambia colores y materiales, no las medidas", function()
			local RoadSegment = require(Source.RoadSegment)
			local theme = table.clone(RoadSegment.THEMES.default)
			theme.road = { color = Color3.fromRGB(200, 170, 120), material = Enum.Material.Sand }
			local plain, themed = build(0), build(0, theme)
			local a, b = named(plain, "Road")[1], named(themed, "Road")[1]
			expect(b.Color).to.equal(theme.road.color)
			expect(b.Material).to.equal(Enum.Material.Sand)
			expect(a.Color == b.Color).to.equal(false)
			expect(a.Size).to.equal(b.Size)
			expect(#plain:GetChildren()).to.equal(#themed:GetChildren())
		end)

		it("el suelo llega a cada lado hasta donde alcanza la vista, que es SPAWN_AHEAD", function()
			local Config = config()
			for _, ahead in { Config.SPAWN_AHEAD, Config.SPAWN_AHEAD + 100 } do
				local low, high = bounds(named(build(0, nil, { SPAWN_AHEAD = ahead }), "Ground")[1])
				expect(near(high.X, Config.ROAD_WIDTH / 2 + ahead)).to.equal(true)
				expect(near(low.X, -Config.ROAD_WIDTH / 2 - ahead)).to.equal(true)
			end
		end)

		it("no construye un tramo cuyo largo rompa el ritmo de las marcas", function()
			local Config = config()
			expect(function()
				build(0, nil, { SEGMENT_LENGTH = Config.SEGMENT_LENGTH - 20 })
			end).to.throw()
		end)

		it("el tema por defecto no se puede modificar desde fuera", function()
			local default = require(Source.RoadSegment).THEMES.default
			for _, name in { "road", "ground", "edge", "mark" } do
				expect(table.isfrozen(default[name])).to.equal(true)
			end
		end)

		it("la niebla se cierra en SPAWN_AHEAD, empieza antes y toma el color del tema", function()
			local Config = config()
			local RoadSegment = require(Source.RoadSegment)
			local lighting = { FogStart = 0, FogEnd = 100000, FogColor = Color3.new(0, 0, 0) }
			RoadSegment.applyFog(lighting, Config)
			expect(lighting.FogEnd).to.equal(Config.SPAWN_AHEAD)
			expect(lighting.FogStart > 0 and lighting.FogStart < lighting.FogEnd).to.equal(true)
			expect(lighting.FogColor).to.equal(RoadSegment.THEMES.default.fog)

			local theme = table.clone(RoadSegment.THEMES.default)
			theme.fog = Color3.fromRGB(200, 170, 120)
			RoadSegment.applyFog(lighting, measures({ SPAWN_AHEAD = Config.SPAWN_AHEAD + 100 }), theme)
			expect(lighting.FogEnd).to.equal(Config.SPAWN_AHEAD + 100)
			expect(lighting.FogColor).to.equal(theme.fog)
		end)
	end)
end
