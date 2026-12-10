--!nonstrict
-- Props: constructores de decorados simples (todo con Parts, sin assets externos).
-- Cada funcion recibe (parent, cframe, opts) y devuelve un Model. Los modelos ya construidos
-- tambien se guardan en TikTokFeed.Scenes.Assets para reutilizarlos/clonarlos.
local Props = {}
local CF, V3, ANG = CFrame.new, Vector3.new, CFrame.Angles
local SMOOTH = Enum.Material.SmoothPlastic

local function P(parent, name, size, cf, color, mat, transp, shape)
	local p = Instance.new("Part")
	p.Name = name
	if shape then
		p.Shape = shape
	end
	p.Size = size
	p.CFrame = cf
	p.Color = color
	p.Material = mat or SMOOTH
	p.Transparency = transp or 0
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.CastShadow = false
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p.Parent = parent
	return p
end
Props.Part = P

local function M(name, parent, _cf)
	local m = Instance.new("Model")
	m.Name = name
	m.Parent = parent
	return m
end
Props.Model = M

local function finish(m, cf)
	if not m.PrimaryPart then
		m.PrimaryPart = m:FindFirstChildWhichIsA("BasePart")
	end
	m:SetAttribute("BuiltAt", cf)
	return m
end

-- Habitacion: suelo + pared del fondo + paredes laterales. La camara mira desde +Z.
function Props.Room(parent, cf, o)
	o = o or {}
	cf = cf or CFrame.identity
	local w, d, h = o.w or 30, o.d or 24, o.h or 16
	local wall = o.wall or Color3.fromRGB(242, 228, 210)
	local m = M("Room", parent)
	P(
		m,
		"Floor",
		V3(w, 0.4, d),
		cf * CF(0, -0.2, 0),
		o.floor or Color3.fromRGB(190, 150, 110),
		o.floorMat or Enum.Material.WoodPlanks
	)
	P(m, "BackWall", V3(w, h, 0.4), cf * CF(0, h / 2, -d / 2), wall)
	P(m, "LeftWall", V3(0.4, h, d), cf * CF(-w / 2, h / 2, 0), o.wall2 or wall)
	P(m, "RightWall", V3(0.4, h, d), cf * CF(w / 2, h / 2, 0), o.wall2 or wall)
	P(m, "Baseboard", V3(w, 0.5, 0.2), cf * CF(0, 0.25, -d / 2 + 0.25), Color3.fromRGB(255, 255, 255))
	if o.stripe ~= false then
		P(
			m,
			"WallStripe",
			V3(w, 0.3, 0.1),
			cf * CF(0, h * 0.38, -d / 2 + 0.25),
			o.stripeColor or Color3.fromRGB(220, 200, 180)
		)
	end
	return finish(m, cf)
end

function Props.Table(parent, cf, o)
	o = o or {}
	local w, d, h = o.w or 8, o.d or 4, o.h or 3
	local wood = o.color or Color3.fromRGB(150, 98, 60)
	local m = M("Table", parent)
	P(m, "Top", V3(w, 0.35, d), cf * CF(0, h - 0.175, 0), wood, Enum.Material.Wood)
	for _, xz in ipairs({ { -1, -1 }, { 1, -1 }, { -1, 1 }, { 1, 1 } }) do
		P(
			m,
			"Leg",
			V3(0.35, h - 0.35, 0.35),
			cf * CF(xz[1] * (w / 2 - 0.4), (h - 0.35) / 2, xz[2] * (d / 2 - 0.4)),
			wood:Lerp(Color3.new(0, 0, 0), 0.2),
			Enum.Material.Wood
		)
	end
	m.PrimaryPart = m.Top
	return finish(m, cf)
end

-- Vaso con agua. Origen en la base del vaso.
function Props.Glass(parent, cf, o)
	o = o or {}
	local m = M("Glass", parent)
	local h, r = o.h or 1.1, o.r or 0.7
	local up = ANG(0, 0, math.pi / 2)
	local g = P(
		m,
		"Cup",
		V3(h, r, r),
		cf * CF(0, h / 2, 0) * up,
		Color3.fromRGB(200, 235, 255),
		Enum.Material.SmoothPlastic,
		0.45,
		Enum.PartType.Cylinder
	)
	P(
		m,
		"Water",
		V3(h * 0.62, r * 0.86, r * 0.86),
		cf * CF(0, h * 0.33, 0) * up,
		Color3.fromRGB(80, 170, 240),
		SMOOTH,
		0.25,
		Enum.PartType.Cylinder
	)
	P(
		m,
		"Rim",
		V3(0.06, r * 1.04, r * 1.04),
		cf * CF(0, h, 0) * up,
		Color3.fromRGB(235, 250, 255),
		SMOOTH,
		0.2,
		Enum.PartType.Cylinder
	)
	m.PrimaryPart = g
	return finish(m, cf)
end

function Props.Sofa(parent, cf, o)
	o = o or {}
	local col = o.color or Color3.fromRGB(110, 140, 200)
	local w = o.w or 10
	local m = M("Sofa", parent)
	local base =
		P(m, "Base", V3(w, 1.2, 4), cf * CF(0, 0.9, 0), col:Lerp(Color3.new(0, 0, 0), 0.15), Enum.Material.Fabric)
	P(m, "SeatL", V3(w / 2 - 1.1, 0.7, 3.4), cf * CF(-w / 4 + 0.05, 1.85, 0.2), col, Enum.Material.Fabric)
	P(m, "SeatR", V3(w / 2 - 1.1, 0.7, 3.4), cf * CF(w / 4 - 0.05, 1.85, 0.2), col, Enum.Material.Fabric)
	P(m, "Back", V3(w, 3, 1), cf * CF(0, 2.8, -1.6), col:Lerp(Color3.new(0, 0, 0), 0.08), Enum.Material.Fabric)
	P(m, "ArmL", V3(1, 2.2, 4), cf * CF(-w / 2 + 0.5, 1.6, 0), col:Lerp(Color3.new(0, 0, 0), 0.1), Enum.Material.Fabric)
	P(m, "ArmR", V3(1, 2.2, 4), cf * CF(w / 2 - 0.5, 1.6, 0), col:Lerp(Color3.new(0, 0, 0), 0.1), Enum.Material.Fabric)
	P(
		m,
		"Pillow",
		V3(1.8, 1.6, 0.6),
		cf * CF(w / 2 - 2, 2.8, -0.9) * ANG(0.2, 0.2, 0.15),
		Color3.fromRGB(250, 220, 120),
		Enum.Material.Fabric
	)
	m.PrimaryPart = base
	return finish(m, cf)
end

-- Ventana en la pared con cielo y sol detras. cf = centro de la ventana (en la cara de la pared).
function Props.Window(parent, cf, o)
	o = o or {}
	local w, h = o.w or 7, o.h or 6
	local frame = Color3.fromRGB(255, 255, 255)
	local m = M("Window", parent)
	P(m, "Sky", V3(w, h, 0.1), cf * CF(0, 0, -0.05), Color3.fromRGB(120, 190, 250), SMOOTH)
	P(
		m,
		"Sun",
		V3(1.8, 1.8, 0.1),
		cf * CF(w * 0.22, h * 0.2, 0.02),
		Color3.fromRGB(255, 215, 70),
		SMOOTH,
		0,
		Enum.PartType.Cylinder
	).CFrame = cf
		* CF(w * 0.22, h * 0.2, 0.02)
		* ANG(0, math.pi / 2, 0)
	P(m, "Hill", V3(w, h * 0.3, 0.1), cf * CF(0, -h * 0.38, 0.03), Color3.fromRGB(110, 190, 100), SMOOTH)
	P(m, "Cloud", V3(1.8, 0.6, 0.1), cf * CF(-w * 0.2, h * 0.25, 0.03), Color3.fromRGB(255, 255, 255), SMOOTH)
	P(m, "FrameTop", V3(w + 0.6, 0.4, 0.5), cf * CF(0, h / 2, 0.2), frame)
	P(m, "FrameBottom", V3(w + 1.2, 0.5, 1.4), cf * CF(0, -h / 2, 0.6), frame)
	P(m, "FrameL", V3(0.4, h, 0.5), cf * CF(-w / 2, 0, 0.2), frame)
	P(m, "FrameR", V3(0.4, h, 0.5), cf * CF(w / 2, 0, 0.2), frame)
	P(m, "FrameMidV", V3(0.2, h, 0.3), cf * CF(0, 0, 0.15), frame)
	P(m, "FrameMidH", V3(w, 0.2, 0.3), cf * CF(0, 0, 0.15), frame)
	P(m, "Pane", V3(w, h, 0.05), cf * CF(0, 0, 0.1), Color3.fromRGB(220, 240, 255), SMOOTH, 0.85)
	m.PrimaryPart = m.FrameBottom
	return finish(m, cf)
end

-- Rayo de sol sobre el suelo (rectangulo amarillo semitransparente).
function Props.Sunbeam(parent, cf, o)
	o = o or {}
	local m = M("Sunbeam", parent)
	P(
		m,
		"Beam",
		V3(o.w or 6, 0.05, o.d or 5),
		cf * CF(0, 0.03, 0) * ANG(0, o.yaw or 0.25, 0),
		Color3.fromRGB(255, 230, 140),
		Enum.Material.Neon,
		0.45
	)
	return finish(m, cf)
end

function Props.Counter(parent, cf, o)
	o = o or {}
	local w = o.w or 12
	local m = M("KitchenCounter", parent)
	local cab = P(m, "Cabinet", V3(w, 3.4, 2.6), cf * CF(0, 1.7, 0), Color3.fromRGB(245, 245, 240))
	P(m, "Top", V3(w + 0.3, 0.3, 2.9), cf * CF(0, 3.55, 0.05), Color3.fromRGB(90, 90, 100), Enum.Material.Marble)
	for i = 0, 3 do
		local x = -w / 2 + w / 8 + i * (w / 4)
		P(m, "Door", V3(w / 4 - 0.3, 2.8, 0.1), cf * CF(x, 1.75, 1.32), Color3.fromRGB(235, 238, 232))
		P(m, "Handle", V3(0.6, 0.12, 0.15), cf * CF(x, 2.8, 1.4), Color3.fromRGB(150, 150, 160), Enum.Material.Metal)
	end
	P(m, "Jar", V3(0.9, 1.3, 0.9), cf * CF(-w / 2 + 1.5, 4.35, 0), Color3.fromRGB(240, 180, 90), SMOOTH, 0.1)
	P(m, "JarLid", V3(1, 0.2, 1), cf * CF(-w / 2 + 1.5, 5.1, 0), Color3.fromRGB(200, 60, 60))
	P(
		m,
		"Bowl",
		V3(0.6, 1.6, 1.6),
		cf * CF(w / 2 - 2, 4.0, 0) * ANG(0, 0, math.pi / 2),
		Color3.fromRGB(250, 250, 250),
		SMOOTH,
		0,
		Enum.PartType.Cylinder
	)
	P(
		m,
		"Apple",
		V3(0.6, 0.6, 0.6),
		cf * CF(w / 2 - 2.2, 4.45, 0.1),
		Color3.fromRGB(220, 50, 50),
		SMOOTH,
		0,
		Enum.PartType.Ball
	)
	P(
		m,
		"Lemon",
		V3(0.5, 0.5, 0.5),
		cf * CF(w / 2 - 1.7, 4.4, -0.2),
		Color3.fromRGB(250, 220, 60),
		SMOOTH,
		0,
		Enum.PartType.Ball
	)
	m.PrimaryPart = cab
	return finish(m, cf)
end

-- Calcetin verde tumbado (parece un pepino desde el suelo). Origen en el suelo.
function Props.Sock(parent, cf, o)
	o = o or {}
	local col = o.color or Color3.fromRGB(70, 165, 70)
	local m = M("Sock", parent)
	local tube =
		P(m, "Tube", V3(2.0, 0.55, 0.55), cf * CF(0, 0.28, 0), col, Enum.Material.Fabric, 0, Enum.PartType.Cylinder)
	P(
		m,
		"Cuff",
		V3(0.35, 0.6, 0.6),
		cf * CF(-1.0, 0.3, 0),
		col:Lerp(Color3.new(1, 1, 1), 0.35),
		Enum.Material.Fabric,
		0,
		Enum.PartType.Cylinder
	)
	P(
		m,
		"Stripe1",
		V3(0.12, 0.57, 0.57),
		cf * CF(-0.55, 0.28, 0),
		Color3.fromRGB(250, 250, 250),
		Enum.Material.Fabric,
		0,
		Enum.PartType.Cylinder
	)
	P(
		m,
		"Stripe2",
		V3(0.12, 0.57, 0.57),
		cf * CF(-0.3, 0.28, 0),
		Color3.fromRGB(250, 250, 250),
		Enum.Material.Fabric,
		0,
		Enum.PartType.Cylinder
	)
	P(m, "Heel", V3(0.6, 0.6, 0.6), cf * CF(1.0, 0.3, 0), col, Enum.Material.Fabric, 0, Enum.PartType.Ball)
	P(
		m,
		"Foot",
		V3(1.1, 0.5, 0.52),
		cf * CF(1.15, 0.26, -0.55) * ANG(0, math.pi / 2, 0),
		col,
		Enum.Material.Fabric,
		0,
		Enum.PartType.Cylinder
	)
	P(
		m,
		"Toe",
		V3(0.52, 0.5, 0.52),
		cf * CF(1.15, 0.26, -1.1),
		col:Lerp(Color3.new(1, 1, 1), 0.35),
		Enum.Material.Fabric,
		0,
		Enum.PartType.Ball
	)
	m.PrimaryPart = tube
	return finish(m, cf)
end

-- "Pepino" de verdad (para reutilizar en otros clips).
function Props.Cucumber(parent, cf, _o)
	local m = M("Cucumber", parent)
	local col = Color3.fromRGB(50, 120, 50)
	local body = P(m, "Body", V3(2.4, 0.6, 0.6), cf * CF(0, 0.3, 0), col, SMOOTH, 0, Enum.PartType.Cylinder)
	P(m, "EndA", V3(0.6, 0.6, 0.6), cf * CF(-1.2, 0.3, 0), col, SMOOTH, 0, Enum.PartType.Ball)
	P(m, "EndB", V3(0.6, 0.6, 0.6), cf * CF(1.2, 0.3, 0), col, SMOOTH, 0, Enum.PartType.Ball)
	for i = -2, 2 do
		P(
			m,
			"Bump",
			V3(0.12, 0.12, 0.12),
			cf * CF(i * 0.4, 0.6, (i % 2) * 0.1),
			Color3.fromRGB(120, 180, 90),
			SMOOTH,
			0,
			Enum.PartType.Ball
		)
	end
	m.PrimaryPart = body
	return finish(m, cf)
end

function Props.Rug(parent, cf, o)
	o = o or {}
	local m = M("Rug", parent)
	P(
		m,
		"Rug",
		V3(o.w or 8, 0.08, o.d or 6),
		cf * CF(0, 0.04, 0),
		o.color or Color3.fromRGB(230, 130, 120),
		Enum.Material.Fabric
	)
	P(
		m,
		"Inner",
		V3((o.w or 8) - 1.2, 0.1, (o.d or 6) - 1.2),
		cf * CF(0, 0.05, 0),
		Color3.fromRGB(250, 235, 210),
		Enum.Material.Fabric
	)
	return finish(m, cf)
end

function Props.Plant(parent, cf, _o)
	local m = M("Plant", parent)
	P(m, "Pot", V3(1.4, 1.4, 1.4), cf * CF(0, 0.7, 0), Color3.fromRGB(200, 110, 70))
	for i = 1, 5 do
		local a = i * 1.25
		P(
			m,
			"Leaf",
			V3(0.5, 2.2, 0.15),
			cf * CF(math.cos(a) * 0.3, 2.2, math.sin(a) * 0.3) * ANG(math.sin(a) * 0.4, a, math.cos(a) * 0.4),
			Color3.fromRGB(60, 150, 70)
		)
	end
	return finish(m, cf)
end

function Props.Frame(parent, cf, o)
	o = o or {}
	local m = M("WallPicture", parent)
	P(m, "Frame", V3(2.6, 2, 0.15), cf, Color3.fromRGB(80, 60, 50))
	P(m, "Art", V3(2.2, 1.6, 0.05), cf * CF(0, 0, 0.08), o.color or Color3.fromRGB(250, 200, 120))
	P(
		m,
		"Dot",
		V3(0.7, 0.7, 0.05),
		cf * CF(0.4, 0.2, 0.11),
		Color3.fromRGB(240, 120, 90),
		SMOOTH,
		0,
		Enum.PartType.Ball
	)
	return finish(m, cf)
end

return Props
