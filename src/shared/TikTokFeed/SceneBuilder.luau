--!nonstrict
-- SceneBuilder: construye en tiempo de ejecución el decorado de cada clip (sin archivos .rbxm).
-- Uso: local model = SceneBuilder.build("Vasito") -- Model nuevo, sin padre; nil si no existe.
-- Coordenadas: cada escena está centrada en el origen; la cámara mira desde +Z hacia -Z.
-- Los gatos se crean como "placeholder" y SceneScripts los sustituye con Cat.fromPlaceholder.
local Cat = require(script.Parent.CatFactory)
local Blocky = require(script.Parent.BlockyFactory)
local Props = require(script.Parent.Props)

local Builder = {}
local CF, V3, ANG = CFrame.new, Vector3.new, CFrame.Angles
local FACE_CAM = ANG(0, math.pi, 0)

local function placeholderCat(parent, name, cf, opts)
	opts.name = name
	local c = Cat.new(opts)
	c.state.root = cf
	if opts.pitch then
		c.state.pitch = opts.pitch
	end
	if opts.face then
		c:SetFace(opts.face)
	end
	c:Apply()
	c.Model:SetAttribute("RootCFrame", cf)
	c.Model:SetAttribute("Placeholder", true)
	c.Model.Parent = parent
	return c
end

local function newScene(name, light)
	local m = Instance.new("Model")
	m.Name = name
	m:SetAttribute("Ambient", light.ambient)
	m:SetAttribute("LightColor", light.color)
	m:SetAttribute("LightDirection", light.dir)
	m:SetAttribute("Background", light.bg)
	return m
end

local builders = {}

-- 1. Gato que juzga (3 AM)
function builders.Juzga()
	local m = newScene("Juzga", {
		ambient = Color3.fromRGB(95, 100, 140),
		color = Color3.fromRGB(170, 175, 235),
		dir = V3(0.4, -0.8, -1),
		bg = Color3.fromRGB(10, 12, 30),
	})
	Props.Room(m, CF(0, 0, 0), {
		w = 30,
		d = 24,
		wall = Color3.fromRGB(120, 125, 165),
		floor = Color3.fromRGB(110, 90, 80),
	})
	Props.Sofa(m, CF(1, 0, -8.5), { color = Color3.fromRGB(80, 90, 140), w = 11 })
	local win = Props.Window(m, CF(-7, 8.5, -11.75), { w = 6, h = 5 })
	win.Sky.Color = Color3.fromRGB(20, 26, 70)
	win.Hill.Color = Color3.fromRGB(25, 45, 40)
	win.Sun.Color = Color3.fromRGB(240, 240, 210)
	win.Cloud.Color = Color3.fromRGB(70, 80, 120)
	Props.Plant(m, CF(9, 0, -9))
	Props.Rug(m, CF(0, 0, 0), { color = Color3.fromRGB(110, 80, 150), w = 9, d = 7 })
	Props.Frame(m, CF(6, 7, -11.7), { color = Color3.fromRGB(150, 160, 220) })
	placeholderCat(m, "Cat", CF(0, 0, 0) * FACE_CAM, { color = "gris", pitch = 0.45, face = "judge" })
	return m
end

-- 2. Vasito al borde
function builders.Vasito()
	local m = newScene("Vasito", {
		ambient = Color3.fromRGB(175, 170, 165),
		color = Color3.fromRGB(255, 240, 220),
		dir = V3(-0.5, -1, -0.6),
		bg = Color3.fromRGB(240, 230, 210),
	})
	Props.Room(m, CF(0, 0, 0), {
		w = 30,
		d = 24,
		wall = Color3.fromRGB(250, 236, 214),
		floor = Color3.fromRGB(205, 165, 120),
	})
	Props.Counter(m, CF(-3, 0, -10.4), { w = 14 })
	Props.Window(m, CF(7, 8, -11.75), { w = 6, h = 5 })
	Props.Table(m, CF(-2, 0, 0), { w = 8, d = 4, h = 3 })
	Props.Glass(m, CF(0.9, 3, 0.7))
	placeholderCat(m, "Cat", CF(-0.6, 3, -0.2) * FACE_CAM, { color = "naranja" })
	return m
end

-- 3. Gato aplaudiendo
function builders.Aplausos()
	local m = newScene("Aplausos", {
		ambient = Color3.fromRGB(165, 155, 160),
		color = Color3.fromRGB(255, 225, 200),
		dir = V3(-0.4, -1, -0.8),
		bg = Color3.fromRGB(40, 30, 50),
	})
	Props.Room(m, CF(0, 0, 0), {
		w = 30,
		d = 24,
		wall = Color3.fromRGB(200, 170, 210),
		floor = Color3.fromRGB(150, 110, 90),
	})
	Props.Sofa(m, CF(0, 0, -8.5), { color = Color3.fromRGB(230, 120, 140), w = 12 })
	local win = Props.Window(m, CF(-8, 8.5, -11.75), { w = 5, h = 5 })
	win.Sky.Color = Color3.fromRGB(30, 30, 80)
	win.Hill.Color = Color3.fromRGB(30, 50, 45)
	win.Sun.Color = Color3.fromRGB(245, 245, 220)
	Props.Rug(m, CF(0, 0, 0), { color = Color3.fromRGB(250, 200, 90), w = 8, d = 7 })
	Props.Plant(m, CF(9, 0, -9))
	Props.Frame(m, CF(6.5, 8, -11.7))
	placeholderCat(
		m,
		"Cat",
		CF(0, 0, 0) * FACE_CAM,
		{ color = "blanco", humanHands = true, pitch = 1.1, face = "weird" }
	)
	return m
end

-- 4. POV: eres un pepino
function builders.Pepino()
	local m = newScene("Pepino", {
		ambient = Color3.fromRGB(175, 175, 180),
		color = Color3.fromRGB(255, 248, 235),
		dir = V3(-0.3, -1, -0.5),
		bg = Color3.fromRGB(230, 235, 240),
	})
	Props.Room(m, CF(0, 0, 0), {
		w = 40,
		d = 26,
		wall = Color3.fromRGB(215, 235, 230),
		floor = Color3.fromRGB(235, 235, 230),
		floorMat = Enum.Material.Marble,
		stripe = false,
	})
	Props.Counter(m, CF(0, 0, -11.4), { w = 20 })
	Props.Plant(m, CF(-12, 0, -10))
	Props.Sock(m, CF(0, 0, 4.6) * ANG(0, 0.15, 0))
	placeholderCat(m, "Cat", CF(-9, 0, 0) * ANG(0, -math.pi / 2, 0), { color = "negro" })
	return m
end

-- 5. Me transformo en gatito
function builders.Gatito()
	local m = newScene("Gatito", {
		ambient = Color3.fromRGB(175, 165, 170),
		color = Color3.fromRGB(255, 235, 220),
		dir = V3(-0.4, -1, -0.7),
		bg = Color3.fromRGB(255, 220, 230),
	})
	Props.Room(m, CF(0, 0, 0), {
		w = 30,
		d = 24,
		wall = Color3.fromRGB(255, 210, 220),
		floor = Color3.fromRGB(200, 160, 130),
	})
	Props.Rug(m, CF(0, 0, 0), { color = Color3.fromRGB(150, 210, 240), w = 9, d = 7 })
	Props.Sofa(m, CF(0, 0, -8.5), { color = Color3.fromRGB(150, 190, 230), w = 12 })
	Props.Plant(m, CF(-9, 0, -9))
	Props.Frame(m, CF(-5, 8, -11.7), { color = Color3.fromRGB(255, 180, 200) })
	Props.Frame(m, CF(5, 8, -11.7), { color = Color3.fromRGB(180, 230, 200) })
	local bl = Blocky.new({ name = "Blocky" })
	bl.state.root = CF(0, 0, 0) * FACE_CAM
	bl:Apply()
	bl.Model.Parent = m
	placeholderCat(
		m,
		"Kitten",
		CF(0, 0, 0) * FACE_CAM,
		{ color = "naranja", scale = 0.75, headScale = 1.3, chubby = 1.35, face = "smile" }
	)
	m.Kitten:PivotTo(CF(0, -200, 0))
	return m
end

-- 6. Mi luna, mi miau
function builders.Luna()
	local m = newScene("Luna", {
		ambient = Color3.fromRGB(180, 165, 150),
		color = Color3.fromRGB(255, 225, 180),
		dir = V3(0.6, -0.8, 0.4),
		bg = Color3.fromRGB(255, 235, 200),
	})
	Props.Room(m, CF(0, 0, 0), {
		w = 40,
		d = 24,
		wall = Color3.fromRGB(245, 225, 195),
		floor = Color3.fromRGB(185, 140, 100),
	})
	Props.Window(m, CF(-8, 7.5, -11.75), { w = 7, h = 6 })
	Props.Part(m, "WindowSeat", V3(8, 3, 3.4), CF(-8, 1.5, -10.2), Color3.fromRGB(250, 250, 245))
	Props.Part(
		m,
		"SeatCushion",
		V3(7.4, 0.4, 3),
		CF(-8, 3.2, -10.1),
		Color3.fromRGB(240, 170, 120),
		Enum.Material.Fabric
	)
	Props.Sunbeam(m, CF(-3, 0, -2), { w = 6, d = 5, yaw = 0.35 })
	Props.Rug(m, CF(-3, 0, -2), { color = Color3.fromRGB(200, 120, 90), w = 9, d = 7 })
	m.Sunbeam:PivotTo(CF(-3, 0.06, -2) * ANG(0, 0.35, 0))
	Props.Sofa(m, CF(9, 0, -7), { color = Color3.fromRGB(120, 160, 120), w = 10 })
	Props.Plant(m, CF(15, 0, -9))
	Props.Frame(m, CF(9, 8, -11.7))
	placeholderCat(m, "Cat", CF(-3, 0, -2) * ANG(0, -math.pi / 2, 0), { color = "negro", face = "sleep" })
	return m
end

-- Plantillas ya construidas: cada clip se construye una vez y luego se clona.
local templates = {}

function Builder.build(name: string): Model?
	local template = templates[name]
	if not template then
		local fn = builders[name]
		if not fn then
			return nil
		end
		template = fn()
		templates[name] = template
	end
	return template:Clone()
end

return Builder
