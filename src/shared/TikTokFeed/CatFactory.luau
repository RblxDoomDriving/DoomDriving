--!nonstrict
-- CatFactory: gato cuadradito pero tierno hecho solo con Parts (sirve dentro de ViewportFrame/WorldModel).
-- Uso:
--   local Cat = require(ReplicatedStorage.Shared.TikTokFeed.CatFactory)
--   local gato = Cat.new({color="naranja", scale=1, headScale=1, chubby=1, humanHands=false})
--   gato.Model.Parent = worldModel
--   gato.state.root = CFrame.new(0,0,0) * CFrame.Angles(0, math.pi, 0) -- mira a +Z (a la camara)
--   gato:SetFace("judge")            -- normal | blink | judge | surprise | smile | weird | sleep
--   gato.state.eyeOpen = 0.3          -- (opcional) fuerza apertura de ojos 0..1
--   gato.state.paws.FL = CFrame.Angles(math.rad(60),0,0) -- rota la pata desde el hombro (nil = apoyada en el suelo)
--   gato.state.tailSwing = 0.4
--   gato:Apply()                      -- llamar cada frame despues de cambiar state
-- Espacio del gato: origen en el suelo bajo el cuerpo, frente = -Z, arriba = +Y.

local Cat = {}
Cat.__index = Cat

Cat.Palettes = {
	naranja = {
		fur = Color3.fromRGB(236, 140, 52),
		light = Color3.fromRGB(255, 230, 200),
		stripe = Color3.fromRGB(196, 96, 28),
		eye = Color3.fromRGB(150, 205, 70),
		mouth = Color3.fromRGB(70, 30, 25),
	},
	gris = {
		fur = Color3.fromRGB(134, 138, 150),
		light = Color3.fromRGB(226, 228, 234),
		stripe = Color3.fromRGB(88, 92, 104),
		eye = Color3.fromRGB(235, 190, 55),
		mouth = Color3.fromRGB(45, 35, 40),
	},
	negro = {
		fur = Color3.fromRGB(36, 36, 42),
		light = Color3.fromRGB(92, 92, 104),
		stripe = nil,
		eye = Color3.fromRGB(245, 205, 45),
		mouth = Color3.fromRGB(15, 10, 12),
		whisker = Color3.fromRGB(200, 200, 205),
	},
	blanco = {
		fur = Color3.fromRGB(248, 246, 242),
		light = Color3.fromRGB(255, 236, 236),
		stripe = nil,
		eye = Color3.fromRGB(95, 170, 235),
		mouth = Color3.fromRGB(80, 40, 45),
	},
}

local PINK = Color3.fromRGB(255, 150, 172)
local SKIN = Color3.fromRGB(238, 198, 162)
local WHITE = Color3.fromRGB(255, 255, 255)
local BLACK = Color3.fromRGB(12, 12, 14)
local CF, V3, ANG = CFrame.new, Vector3.new, CFrame.Angles
local IDENT = CFrame.identity

-- Presets de cara
Cat.Faces = {
	normal = { open = 1, eyeScale = 1, pupil = Vector2.new(0.14, 0.42), mouth = "w", mouthAngle = 0.45 },
	blink = { open = 0, eyeScale = 1, pupil = Vector2.new(0.14, 0.42), mouth = "w", mouthAngle = 0.45 },
	judge = {
		open = 0.42,
		eyeScale = 1,
		pupil = Vector2.new(0.11, 0.30),
		mouth = "flat",
		mouthAngle = 0,
		brows = "judge",
	},
	surprise = { open = 1, eyeScale = 1.25, pupil = Vector2.new(0.30, 0.34), mouth = "o", brows = "up" },
	smile = {
		open = 1,
		lowLid = 0.55,
		eyeScale = 1,
		pupil = Vector2.new(0.16, 0.40),
		mouth = "w",
		mouthAngle = 0.75,
		blush = true,
	},
	weird = { open = 1, eyeScale = 1.15, pupil = Vector2.new(0.09, 0.11), mouth = "teeth" },
	sleep = { open = 0, eyeScale = 1, pupil = Vector2.new(0.14, 0.42), mouth = "w", mouthAngle = 0.3, blush = true },
}

local function mk(model, name, size, color, mat, transp)
	local p = Instance.new("Part")
	p.Name = name
	p.Size = size
	p.Color = color
	p.Material = mat or Enum.Material.SmoothPlastic
	p.Transparency = transp or 0
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.CastShadow = false
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p.Parent = model
	return p
end

local function mkWedge(model, name, size, color)
	local p = Instance.new("WedgePart")
	p.Name = name
	p.Size = size
	p.Color = color
	p.Material = Enum.Material.SmoothPlastic
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.CastShadow = false
	p.Parent = model
	return p
end

function Cat.new(opts)
	opts = opts or {}
	local self = setmetatable({}, Cat)
	self.colorName = opts.color or "naranja"
	local pal = Cat.Palettes[self.colorName] or Cat.Palettes.naranja
	self.pal = pal
	self.s = opts.scale or 1
	self.hs = opts.headScale or 1
	self.ch = opts.chubby or 1
	self.humanHands = opts.humanHands == true

	-- opts.model: reutiliza las piezas de un gato ya construido (placeholder clonado) en vez de crearlas.
	local reuse = opts.model
	local m = reuse or Instance.new("Model")
	m.Name = opts.name or ("Cat_" .. self.colorName)
	m:SetAttribute("CatColor", self.colorName)
	m:SetAttribute("CatScale", self.s)
	m:SetAttribute("HeadScale", self.hs)
	m:SetAttribute("Chubby", self.ch)
	m:SetAttribute("HumanHands", self.humanHands)
	self.Model = m

	local s, hs, ch = self.s, self.hs, self.ch
	local P = {}
	self.P = P
	local function add(name, size, color, mat)
		P[name] = reuse and m:FindFirstChild(name) or mk(m, name, size, color, mat)
		return P[name]
	end

	-- cuerpo
	add("Body", V3(2.0 * ch, 1.5 * ch, 3.0) * s, pal.fur)
	m.PrimaryPart = P.Body
	add("Chest", V3(1.25 * ch, 0.95 * ch, 0.06) * s, pal.light)
	if pal.stripe then
		for i = 1, 3 do
			add("Stripe" .. i, V3(1.3 * ch, 0.06, 0.28) * s, pal.stripe)
		end
	end
	-- patas
	for _, k in ipairs({ "FL", "FR", "BL", "BR" }) do
		add("Leg" .. k, V3(0.5 * (0.8 + 0.2 * ch), 1.1, 0.5 * (0.8 + 0.2 * ch)) * s, pal.fur)
		add("Sock" .. k, V3(0.54 * (0.8 + 0.2 * ch), 0.26, 0.56 * (0.8 + 0.2 * ch)) * s, pal.light)
	end
	if self.humanHands then
		for _, k in ipairs({ "FL", "FR" }) do
			add("Hand" .. k, V3(0.16, 0.5, 0.46) * s, SKIN)
			add("Thumb" .. k, V3(0.14, 0.26, 0.13) * s, SKIN)
			add("Fingers" .. k, V3(0.14, 0.32, 0.44) * s, SKIN)
		end
	end
	-- cola
	for i = 1, 3 do
		add("Tail" .. i, V3(0.34, 0.34, 0.86) * s * (1 - (i - 1) * 0.08), (i == 3 and pal.stripe) or pal.fur)
	end
	-- cabeza
	local headW = 2.1 * (0.9 + 0.1 * ch)
	self.headW = headW
	add("Head", V3(headW, 1.75, 1.7) * s * hs, pal.fur)
	if pal.stripe then
		for i = 1, 3 do
			add("HeadStripe" .. i, V3(0.14, 0.05, 0.6) * s * hs, pal.stripe)
		end
	end
	for _, side in ipairs({ "L", "R" }) do
		P["Ear" .. side] = reuse and m:FindFirstChild("Ear" .. side)
			or mkWedge(m, "Ear" .. side, V3(0.22, 0.8, 0.7) * s * hs, pal.fur)
		P["EarIn" .. side] = reuse and m:FindFirstChild("EarIn" .. side)
			or mkWedge(m, "EarIn" .. side, V3(0.06, 0.5, 0.42) * s * hs, PINK)
		add("Eye" .. side, V3(0.46, 0.52, 0.04) * s * hs, pal.eye)
		add("Pupil" .. side, V3(0.14, 0.42, 0.02) * s * hs, BLACK)
		add("Shine" .. side, V3(0.1, 0.1, 0.02) * s * hs, WHITE)
		add("Lid" .. side, V3(0.52, 0.2, 0.02) * s * hs, pal.fur)
		add("LowLid" .. side, V3(0.52, 0.2, 0.02) * s * hs, pal.fur)
		add("Brow" .. side, V3(0.5, 0.08, 0.02) * s * hs, pal.mouth)
		add("Closed" .. side, V3(0.44, 0.06, 0.02) * s * hs, pal.mouth)
		add("Blush" .. side, V3(0.28, 0.13, 0.02) * s * hs, PINK)
		add("Mouth" .. side, V3(0.24, 0.05, 0.03) * s * hs, pal.mouth)
		for i = 1, 3 do
			add("Whisker" .. side .. i, V3(0.75, 0.03, 0.03) * s * hs, pal.whisker or Color3.fromRGB(60, 55, 55))
		end
	end
	add("Muzzle", V3(0.95, 0.5, 0.12) * s * hs, pal.light)
	add("Nose", V3(0.24, 0.14, 0.06) * s * hs, PINK)
	add("MouthO", V3(0.26, 0.28, 0.03) * s * hs, Color3.fromRGB(120, 30, 40))
	add("Lips", V3(1.3, 0.42, 0.03) * s * hs, Color3.fromRGB(120, 30, 40))
	add("Teeth", V3(1.16, 0.3, 0.02) * s * hs, WHITE)
	for i = 1, 4 do
		add("Tooth" .. i, V3(0.025, 0.3, 0.01) * s * hs, Color3.fromRGB(150, 140, 130))
	end
	add("TeethLine", V3(1.16, 0.025, 0.01) * s * hs, Color3.fromRGB(150, 140, 130))

	self.state = {
		root = CFrame.identity,
		pitch = 0, -- inclina el cuerpo desde la cadera (+ = levanta el pecho)
		lower = 0, -- baja el cuerpo (tumbado)
		head = IDENT, -- rotacion de cabeza (espacio gato)
		paws = {}, -- FL/FR/BL/BR -> CFrame de rotacion, nil = apoyada
		pawLen = 1.1,
		tailLift = -0.45,
		tailSwing = 0,
		face = "normal",
		eyeOpen = nil,
		look = Vector2.zero, -- desplazamiento de pupilas (-1..1)
		breathe = 0,
		squash = 1, -- estira/aplasta en Y
	}
	self:Apply()
	return self
end

function Cat:SetFace(name)
	self.state.face = name
end

local function hide(p, h)
	local t = h and 1 or 0
	if p.Transparency ~= t then
		p.Transparency = t
	end
end

function Cat:Apply()
	local st, P = self.state, self.P
	local s, hs, ch = self.s, self.hs, self.ch
	local root = st.root
	local sq = st.squash or 1
	-- convierte un CFrame del espacio gato (sin escalar) a mundo
	local function W(c)
		return root * (CFrame.new(c.Position.X * s, c.Position.Y * s * sq, c.Position.Z * s) * c.Rotation)
	end

	local bodyY = 0.8 + 0.75 * ch - (st.lower or 0)
	local hip = CF(0, bodyY - 0.5, 1.2)
	local body = hip * ANG(st.pitch or 0, 0, 0) * CF(0, 0.5, -1.2)
	local br = 1 + (st.breathe or 0)
	P.Body.Size = V3(2.0 * ch * br, 1.5 * ch * br, 3.0) * s
	P.Body.CFrame = W(body)
	P.Chest.CFrame = W(body * CF(0, -0.05, -1.52))
	if P.Stripe1 then
		for i = 1, 3 do
			P["Stripe" .. i].CFrame = W(body * CF(0, 0.75 * ch * br + 0.02, -0.5 + 0.6 * (i - 1)))
		end
	end

	-- patas
	local legW = 0.5 * (0.8 + 0.2 * ch)
	for _, k in ipairs({ "FL", "FR", "BL", "BR" }) do
		local sx = (k == "FL" or k == "BL") and -1 or 1
		local front = (k == "FL" or k == "FR")
		local sh = (body * CF(sx * 0.6 * ch, -0.45 * ch, front and -1.0 or 1.0)).Position
		local rot = st.paws[k]
		local len
		if rot == nil then
			rot = IDENT
			len = math.max(0.3, sh.Y)
		else
			len = st.pawLen or 1.1
		end
		local leg = CF(sh) * rot * CF(0, -len / 2, 0)
		local pl = P["Leg" .. k]
		pl.Size = V3(legW, len, legW) * s
		pl.CFrame = W(leg)
		local sock = P["Sock" .. k]
		local hand = P["Hand" .. k]
		if hand then
			hide(sock, true)
			local tip = leg * CF(0, -len / 2, 0)
			hand.CFrame = W(tip * CF(0, -0.2, 0))
			P["Fingers" .. k].CFrame = W(tip * CF(0, -0.58, 0))
			P["Thumb" .. k].CFrame = W(tip * CF(0, -0.15, -0.28) * ANG(-0.5, 0, 0))
		else
			sock.CFrame = W(leg * CF(0, -len / 2 + 0.13, 0))
		end
	end

	-- cola
	local lift, swing = st.tailLift or -0.45, st.tailSwing or 0
	local seg = body * CF(0, 0.35 * ch, 1.4) * ANG(lift, swing, 0) * CF(0, 0, 0.4)
	for i = 1, 3 do
		local tp = P["Tail" .. i]
		tp.CFrame = W(seg)
		seg = seg * CF(0, 0, 0.4) * ANG(lift * 0.7, swing * 0.8, 0) * CF(0, 0, 0.38)
	end

	-- cabeza
	local neck = (body * CF(0, 0.55 * ch, -1.4)).Position
	local head = CF(neck) * (st.head or IDENT) * CF(0, 0.45 * hs, -0.5 * hs)
	P.Head.CFrame = W(head)
	local function F(x, y, z, r)
		local c = head * CF(x * hs, y * hs, z * hs)
		if r then
			c = c * r
		end
		return W(c)
	end
	local hw = self.headW / 2
	if P.HeadStripe1 then
		for i = 1, 3 do
			P["HeadStripe" .. i].CFrame = F(-0.3 + 0.3 * (i - 1), 0.885, -0.3)
		end
	end
	for _, side in ipairs({ "L", "R" }) do
		local sx = side == "L" and -1 or 1
		local earRot = ANG(0, sx * math.pi / 2, 0)
		P["Ear" .. side].CFrame = F(sx * (hw - 0.42), 0.875 + 0.38, 0.05, earRot)
		P["EarIn" .. side].CFrame = F(sx * (hw - 0.40), 0.875 + 0.3, -0.08, earRot)
	end

	-- cara
	local face = Cat.Faces[st.face] or Cat.Faces.normal
	local open = st.eyeOpen or face.open
	local es = face.eyeScale or 1
	local ew, eh = 0.46 * es, 0.52 * es
	local ey = 0.12
	local look = st.look or Vector2.zero
	for _, side in ipairs({ "L", "R" }) do
		local sx = side == "L" and -1 or 1
		local ex = sx * 0.47
		local eye = P["Eye" .. side]
		eye.Size = V3(ew, eh, 0.04) * s * hs
		eye.CFrame = F(ex, ey, -0.86)
		local pu = P["Pupil" .. side]
		pu.Size = V3(face.pupil.X, face.pupil.Y, 0.02) * s * hs
		pu.CFrame = F(ex + look.X * 0.1, ey + look.Y * 0.06, -0.885)
		P["Shine" .. side].CFrame = F(ex + ew * 0.22, ey + eh * 0.26, -0.9)
		-- parpado superior
		local lid = P["Lid" .. side]
		local lidH = (1 - math.clamp(open, 0, 1)) * (eh + 0.04)
		if lidH < 0.015 then
			hide(lid, true)
		else
			hide(lid, false)
			lid.Size = V3(ew + 0.06, lidH, 0.09) * s * hs
			lid.CFrame = F(ex, ey + eh / 2 + 0.02 - lidH / 2, -0.885)
		end
		local cl = P["Closed" .. side]
		hide(cl, open > 0.12)
		cl.CFrame = F(ex, ey - eh / 2 + 0.1, -0.935, ANG(0, 0, sx * 0.12))
		-- parpado inferior (ojos felices)
		local low = P["LowLid" .. side]
		local lowH = (face.lowLid or 0) * eh
		if lowH < 0.015 or open < 0.05 then
			hide(low, true)
		else
			hide(low, false)
			low.Size = V3(ew + 0.06, lowH, 0.09) * s * hs
			low.CFrame = F(ex, ey - eh / 2 - 0.02 + lowH / 2, -0.885)
		end
		-- cejas
		local brow = P["Brow" .. side]
		if face.brows == "judge" then
			hide(brow, false)
			brow.CFrame = F(ex, ey + eh / 2 - (1 - open) * eh + 0.06, -0.93, ANG(0, 0, -sx * 0.28))
		elseif face.brows == "up" then
			hide(brow, false)
			brow.CFrame = F(ex, ey + eh / 2 + 0.2, -0.93, ANG(0, 0, sx * 0.2))
		else
			hide(brow, true)
		end
		local blush = P["Blush" .. side]
		hide(blush, not face.blush)
		blush.CFrame = F(sx * 0.72, -0.25, -0.86)
		for i = 1, 3 do
			P["Whisker" .. side .. i].CFrame =
				F(sx * (hw - 0.05), -0.32 + (i - 2) * 0.11, -0.8, ANG(0, 0, sx * (i - 2) * 0.15))
		end
	end
	P.Muzzle.CFrame = F(0, -0.42, -0.86)
	P.Nose.CFrame = F(0, -0.24, -0.95)
	-- boca
	local mouth = face.mouth
	local a = face.mouthAngle or 0.45
	for _, side in ipairs({ "L", "R" }) do
		local sx = side == "L" and -1 or 1
		local mp = P["Mouth" .. side]
		if mouth == "w" then
			hide(mp, false)
			mp.Size = V3(0.24, 0.05, 0.03) * s * hs
			mp.CFrame = F(sx * 0.1, -0.45, -0.935, ANG(0, 0, sx * a))
		elseif mouth == "flat" then
			hide(mp, false)
			mp.Size = V3(0.2, 0.05, 0.03) * s * hs
			mp.CFrame = F(sx * 0.09, -0.46, -0.935)
		else
			hide(mp, true)
		end
	end
	hide(P.MouthO, mouth ~= "o")
	P.MouthO.CFrame = F(0, -0.5, -0.935)
	local teeth = mouth == "teeth"
	hide(P.Lips, not teeth)
	hide(P.Teeth, not teeth)
	hide(P.TeethLine, not teeth)
	P.Lips.CFrame = F(0, -0.5, -0.935)
	P.Teeth.CFrame = F(0, -0.5, -0.955)
	P.TeethLine.CFrame = F(0, -0.5, -0.968)
	for i = 1, 4 do
		local tt = P["Tooth" .. i]
		hide(tt, not teeth)
		tt.CFrame = F(-0.45 + 0.3 * (i - 1), -0.5, -0.97)
	end
end

function Cat:Destroy()
	if self.Model then
		self.Model:Destroy()
	end
	self.Model = nil
end

-- Convierte un modelo "placeholder" (hecho con Cat.new en SceneBuilder y clonado) en un gato animable,
-- reutilizando sus piezas: reconstruirlo desde cero costaba ~10x más que clonar la escena (DOO-11).
function Cat.fromPlaceholder(ph)
	local c = Cat.new({
		color = ph:GetAttribute("CatColor"),
		scale = ph:GetAttribute("CatScale"),
		headScale = ph:GetAttribute("HeadScale"),
		chubby = ph:GetAttribute("Chubby"),
		humanHands = ph:GetAttribute("HumanHands"),
		name = ph.Name,
		model = ph,
	})
	c.state.root = ph:GetAttribute("RootCFrame") or CFrame.identity
	c:Apply()
	return c
end

return Cat
