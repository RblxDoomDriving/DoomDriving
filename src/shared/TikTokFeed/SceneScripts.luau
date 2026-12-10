--!nonstrict
-- SceneScripts: animacion de cada clip. Cada entrada:
--   cues   = { {t=segundos, s="nombreSonido", v=volumen}, ... }  (se disparan en cada vuelta del bucle)
--   init(ctx) -> S        crea gatos/estado (se llama al mostrar el clip)
--   update(ctx, S, t)     pone la pose para el instante t (0..duracion). Es determinista: el bucle es t % duracion.
-- ctx: model, camera, spawnCat(name), play(name, vol), text(str|nil), flash(0..1), fade(0..1), Cat, Blocky, Props
local S = {}

local CF, V3, ANG = CFrame.new, Vector3.new, CFrame.Angles
local PI = math.pi
local FACE_CAM = ANG(0, PI, 0)
local FAR = CF(0, -500, 0)

local function clamp01(x)
	return math.clamp(x, 0, 1)
end
local function prog(t, a, b)
	return clamp01((t - a) / (b - a))
end
local function ease(x)
	return x * x * (3 - 2 * x)
end
local function seg(t, a, b)
	return ease(prog(t, a, b))
end
local function lerp(a, b, x)
	return a + (b - a) * x
end
local function look(cam, pos, target, fov)
	cam.CFrame = CFrame.lookAt(pos, target)
	if fov then
		cam.FieldOfView = fov
	end
end
local function bump(t, a, b) -- 0 -> 1 -> 0 suave entre a y b
	if t <= a or t >= b then
		return 0
	end
	return math.sin((t - a) / (b - a) * PI)
end

-- ======================= 1. Gato que juzga =======================
S.Juzga = {
	cues = {},
	init = function(ctx)
		local cat = ctx.spawnCat("Cat")
		cat.state.pitch = 0.45
		return { cat = cat }
	end,
	update = function(ctx, s, t)
		local c, st = s.cat, s.cat.state
		if t < 3.4 then
			c:SetFace("normal")
			st.eyeOpen = 1 - bump(t, 1.0, 3.4) -- parpadeo MUY lento
		else
			c:SetFace("judge")
			st.eyeOpen = lerp(1, 0.42, seg(t, 3.4, 4.1))
		end
		st.head = ANG(0, 0, 0.13 * seg(t, 4.8, 6.0)) * ANG(-0.04, 0, 0)
		st.breathe = 0.015 * math.sin(t * 2.2)
		st.tailSwing = 0.35 * math.sin(t * 1.3)
		c:Apply()
		local head = c.P.Head.Position
		local d = lerp(11.5, 8.2, seg(t, 0, 8))
		look(ctx.camera, head + V3(0, 0.6, d), head + V3(0, -0.5, 0), 45)
		ctx.text(t > 4.4 and t < 7.8 and "\u{1F928}" or nil)
	end,
}

-- ======================= 2. Vasito al borde =======================
S.Vasito = {
	cues = { { t = 4.32, s = "whoosh", v = 0.6 }, { t = 4.85, s = "glass", v = 0.7 }, { t = 6.3, s = "meow", v = 0.5 } },
	init = function(ctx)
		local cat = ctx.spawnCat("Cat")
		local glass = ctx.model:FindFirstChild("Glass")
		local base0 = CF(0.9, 3, 0.7)
		local offset = base0:ToObjectSpace(glass:GetPivot())
		-- trocitos de vidrio + charco (ocultos hasta el impacto)
		local shards = {}
		for i = 1, 10 do
			local p = ctx.Props.Part(
				ctx.model,
				"Shard",
				V3(0.22, 0.08, 0.16),
				FAR,
				Color3.fromRGB(210, 240, 255),
				Enum.Material.SmoothPlastic,
				1
			)
			local a = i * 2.39
			shards[i] = { p = p, dir = V3(math.cos(a), 0, math.sin(a) * 0.6), r = 0.6 + (i % 4) * 0.35, spin = i * 0.7 }
		end
		local puddle = ctx.Props.Part(
			ctx.model,
			"Puddle",
			V3(0.05, 1, 1),
			FAR,
			Color3.fromRGB(90, 170, 240),
			Enum.Material.SmoothPlastic,
			0.35,
			Enum.PartType.Cylinder
		)
		return { cat = cat, glass = glass, offset = offset, shards = shards, puddle = puddle }
	end,
	update = function(ctx, s, t)
		local c, st = s.cat, s.cat.state
		-- pata delantera del lado del vaso (FL = derecha de pantalla porque el gato mira a camara)
		local a
		if t < 0.6 then
			a = 0
		elseif t < 1.2 then
			a = lerp(0, 25, seg(t, 0.6, 1.2))
		elseif t < 2.8 then
			a = lerp(25, 62, prog(t, 1.2, 2.8))
		elseif t < 4.3 then
			a = 62
		elseif t < 4.5 then
			a = lerp(62, 88, seg(t, 4.3, 4.45))
		else
			a = lerp(88, 0, seg(t, 4.9, 5.4))
		end
		st.paws.FL = (a > 0.5) and ANG(0, 0, -math.rad(a)) or nil
		local footX = 0.0 + 1.1 * math.sin(math.rad(a))

		-- cabeza / cara
		local toGlass = ANG(0, 0.6, 0) * ANG(-0.35, 0, 0)
		local toCam = ANG(0, 0, 0)
		if t < 2.8 then
			st.head = toGlass
			c:SetFace("normal")
			st.eyeOpen = nil
		elseif t < 4.2 then
			st.head = toGlass:Lerp(toCam, seg(t, 2.8, 3.2))
			c:SetFace("judge") -- pausa dramatica mirando a camara
			st.eyeOpen = lerp(1, 0.5, seg(t, 3.0, 3.4))
		elseif t < 5.2 then
			st.head = toCam:Lerp(toGlass, seg(t, 4.2, 4.3))
			c:SetFace("surprise")
			st.eyeOpen = nil
		else
			st.head = toGlass:Lerp(ANG(0, 0, 0.15), seg(t, 5.2, 5.35))
			c:SetFace("smile") -- "no fue mi culpa"
			st.eyeOpen = nil
		end
		st.tailSwing = 0.4 * math.sin(t * 2)
		c:Apply()

		-- vaso
		local gx, gy, ang = 0.9, 3, 0
		local tHit = 999
		if t < 4.35 then
			gx = math.max(0.9, footX + 0.55)
		else
			local x0 = 1.1 * math.sin(math.rad(62)) + 0.55
			local tf = 4.35 + (2.1 - x0) / 5
			tHit = tf + math.sqrt(6 / 40)
			if t < tf then
				gx = x0 + (t - 4.35) * 5
			else
				local dt = math.min(t, tHit) - tf
				gx = 2.1 + dt * 2.5
				gy = 3 - 0.5 * 40 * dt * dt
				ang = dt * 9
			end
		end
		local broken = t >= tHit
		if broken then
			s.glass:PivotTo(FAR)
		else
			local base = CF(gx, gy + 0.55, 0.7) * ANG(0, 0, -ang) * CF(0, -0.55, 0)
			s.glass:PivotTo(base * s.offset)
		end
		local hitX = 2.1 + math.sqrt(6 / 40) * 2.5
		for _, sh in ipairs(s.shards) do
			if broken then
				local u = ease(prog(t, tHit, tHit + 0.45))
				local p = V3(hitX, 0.06 + bump(t, tHit, tHit + 0.45) * 0.6, 0.7) + sh.dir * sh.r * u
				sh.p.CFrame = CF(p) * ANG(0, sh.spin + u * 3, 0)
				sh.p.Transparency = 0.3
			else
				sh.p.Transparency = 1
			end
		end
		if broken then
			local r = 0.3 + 1.6 * ease(prog(t, tHit, tHit + 0.8))
			s.puddle.Size = V3(0.05, r * 2, r * 1.4)
			s.puddle.CFrame = CF(hitX, 0.03, 0.7) * ANG(0, 0, PI / 2)
			s.puddle.Transparency = 0.35
		else
			s.puddle.Transparency = 1
		end

		-- camara: plano general y zoom rapido al final
		local wideP, wideL = V3(1.3, 5.6, 17), V3(1.3, 3.9, 0)
		local head = c.P.Head.Position
		local z = seg(t, 5.3, 5.45)
		local shake = (t > tHit and t < tHit + 0.25) and V3(math.sin(t * 90) * 0.12, math.cos(t * 70) * 0.1, 0) or V3()
		local pos = wideP:Lerp(head + V3(0, 0.4, 9.5), z) + shake
		local tgt = wideL:Lerp(head + V3(0, -0.4, 0), z)
		look(ctx.camera, pos, tgt, lerp(45, 40, z))
		ctx.text((t > 3.2 and t < 4.2) and "\u{1F440}" or (t > 5.6 and "no fue mi culpa \u{1F607}" or nil))
	end,
}

-- ======================= 3. Gato aplaudiendo =======================
local CLAP_T0, CLAP_P = 0.65, 1.3
local clapCues = {}
for k = 0, 5 do
	table.insert(clapCues, { t = CLAP_T0 + k * CLAP_P, s = "clap", v = 0.8 })
end
S.Aplausos = {
	cues = clapCues,
	init = function(ctx)
		local cat = ctx.spawnCat("Cat")
		cat.state.pitch = 1.1
		cat.state.pawLen = 0.95
		cat:SetFace("weird")
		return { cat = cat }
	end,
	update = function(ctx, s, t)
		local c, st = s.cat, s.cat.state
		local ph = 2 * PI * (t - CLAP_T0) / CLAP_P
		local y = 0.08 + 0.5 * (0.5 + 0.5 * math.cos(ph)) -- maximo = manos juntas
		local lift = math.rad(55) + 0.06 * math.cos(ph)
		st.paws.FL = ANG(0, -y, 0) * ANG(lift, 0, 0)
		st.paws.FR = ANG(0, y, 0) * ANG(lift, 0, 0)
		c:SetFace("weird")
		st.eyeOpen = 1 - bump(t, 5.0, 5.35)
		st.head = ANG(0, 0, 0.1 * math.sin(t * 1.1)) * ANG(-0.05, 0, 0)
		st.tailLift = 0.2
		st.tailSwing = 0.5 * math.sin(t * 1.6)
		st.breathe = 0.012 * math.sin(t * 2)
		c:Apply()
		local head = c.P.Head.Position
		local d = lerp(13, 10.5, seg(t, 0, 8))
		look(ctx.camera, head + V3(0, -0.4, d), head + V3(0, -1.6, 0), 45)
		ctx.text(nil)
	end,
}

-- ======================= 4. POV: eres un pepino =======================
S.Pepino = {
	cues = { { t = 3.75, s = "meow", v = 0.6 }, { t = 4.05, s = "boing", v = 0.8 }, { t = 5.6, s = "whoosh", v = 0.6 } },
	init = function(ctx)
		local cat = ctx.spawnCat("Cat")
		return { cat = cat }
	end,
	update = function(ctx, s, t)
		local c, st = s.cat, s.cat.state
		local x, y, yaw = -9, 0, -PI / 2
		local walking, walkSpeed = false, 9
		st.pitch, st.squash, st.lower = 0, 1, 0
		st.tailLift, st.tailSwing = -0.45, 0.3 * math.sin(t * 3)
		st.paws.FL, st.paws.FR, st.paws.BL, st.paws.BR = nil, nil, nil, nil
		st.head = ANG(0, 0, 0)
		c:SetFace("normal")
		if t < 2.6 then
			x = lerp(-9, -0.8, prog(t, 0, 2.6))
			walking = true
		elseif t < 4.05 then
			x = -0.8
			yaw = lerp(-PI / 2, -PI, seg(t, 2.6, 3.1))
			st.head = ANG(-0.45 * seg(t, 3.0, 3.4), 0, 0)
			if t > 3.7 then
				c:SetFace("surprise")
			end
			st.squash = lerp(1, 0.82, seg(t, 3.8, 4.05))
			st.tailLift = lerp(-0.45, -1.3, seg(t, 3.7, 3.9))
		elseif t < 5.3 then
			local u = prog(t, 4.05, 5.3)
			x = lerp(-0.8, 2.6, u)
			y = 4 * 8.5 * u * (1 - u)
			yaw = -PI + u * 0.6
			c:SetFace("surprise")
			st.squash = 1.15
			st.pitch = 0.35
			st.pawLen = 1.1
			st.paws.FL = ANG(0, 0, -0.9)
			st.paws.BL = ANG(0, 0, -0.7)
			st.paws.FR = ANG(0, 0, 0.9)
			st.paws.BR = ANG(0, 0, 0.7)
			st.tailLift = -1.4
		else
			x = lerp(2.6, 15, prog(t, 5.3, 6.2))
			walking = true
			walkSpeed = 16
			c:SetFace("surprise")
			st.tailLift = -1.2
		end
		if walking then
			local ph = t * walkSpeed
			local sw = 0.5 * math.sin(ph)
			st.pawLen = 1.1
			st.paws.FL = ANG(sw, 0, 0)
			st.paws.BR = ANG(sw, 0, 0)
			st.paws.FR = ANG(-sw, 0, 0)
			st.paws.BL = ANG(-sw, 0, 0)
			y = 0.06 * math.abs(math.sin(ph))
		end
		st.root = CF(x, y, 0) * ANG(0, yaw, 0)
		c:Apply()
		-- camara: POV desde el suelo, luego revelacion del calcetin
		local povP, povL = V3(0, 0.75, 9.5), V3(-0.4, 2.4 + 0.25 * y, 0)
		local r = seg(t, 6.0, 6.8)
		local revP = V3(3.2, 6.2, 12.5):Lerp(V3(2.4, 5, 11), seg(t, 6.8, 9))
		local revL = V3(0.6, 0.2, 4.3)
		look(ctx.camera, povP:Lerp(revP, r), povL:Lerp(revL, r), lerp(60, 40, r))
		if t < 3.3 then
			ctx.text("POV: eres un pepino \u{1F952}")
		elseif t > 6.5 then
			ctx.text("...era un calcetin \u{1F9E6}")
		else
			ctx.text(nil)
		end
	end,
}

-- ======================= 5. Me transformo en gatito =======================
S.Gatito = {
	cues = { { t = 4.0, s = "pop", v = 1 }, { t = 5.7, s = "meow", v = 0.6 } },
	init = function(ctx)
		local kitten = ctx.spawnCat("Kitten")
		local bm = ctx.model:FindFirstChild("Blocky")
		bm:Destroy()
		local blocky = ctx.Blocky.new({ name = "Blocky" })
		blocky.Model.Parent = ctx.model
		local sparks = {}
		local cols = {
			Color3.fromRGB(255, 230, 90),
			Color3.fromRGB(255, 255, 255),
			Color3.fromRGB(255, 140, 200),
			Color3.fromRGB(140, 220, 255),
		}
		for i = 1, 18 do
			local p = ctx.Props.Part(
				ctx.model,
				"Sparkle",
				V3(0.35, 0.35, 0.08),
				FAR,
				cols[(i % 4) + 1],
				Enum.Material.Neon,
				1
			)
			local a, e = i * 2.4, ((i * 37) % 10) / 10 - 0.3
			sparks[i] = { p = p, dir = V3(math.cos(a), e + 0.3, math.sin(a) * 0.5).Unit, r = 2.2 + (i % 3) * 0.9 }
		end
		return { kitten = kitten, blocky = blocky, sparks = sparks }
	end,
	update = function(ctx, s, t)
		local POP = 4.0
		local b, k = s.blocky, s.kitten
		if t < POP then
			b.state.root = FACE_CAM
			b.state.crouch = ease(prog(t, 0.4, 3.9)) * 0.95
			b.state.shake = seg(t, 2.4, 3.9)
			b.state.t = t
			k.state.root = FAR
		else
			b.state.root = FAR
			b.state.crouch = 0
			b.state.shake = 0
			k.state.root = FACE_CAM
		end
		b:Apply()
		-- gatito gordito en la misma pose (sentadito, hecho bolita)
		local kst = k.state
		kst.pitch = 0.35
		kst.lower = 0.15
		kst.squash = 1 + 0.12 * bump(t, POP, POP + 0.35)
		k:SetFace(t < POP + 0.9 and "surprise" or "smile")
		kst.eyeOpen = (t > 6.6 and t < 6.85) and 0 or nil
		kst.head = ANG(0, 0, 0.18 * math.sin(t * 1.5) * seg(t, 5, 6))
		kst.tailSwing = 0.6 * math.sin(t * 4)
		kst.breathe = 0.02 * math.sin(t * 3)
		k:Apply()
		-- destellos
		local u = prog(t, POP, POP + 1.3)
		for i, sp in ipairs(s.sparks) do
			if t >= POP and t < POP + 1.3 then
				local p = V3(0, 1.8, 0.5) + sp.dir * sp.r * ease(math.min(1, u * 1.6))
				sp.p.CFrame = CF(p) * ANG(0, 0, t * 6 + i)
				sp.p.Transparency = u * u
			else
				sp.p.Transparency = 1
			end
		end
		ctx.flash(t >= POP and 0.95 * (1 - prog(t, POP, POP + 0.45)) or 0)
		-- camara
		if t < POP then
			local v = seg(t, 0, POP)
			look(ctx.camera, V3(6, 5, 16):Lerp(V3(7, 3.4, 11.5), v), V3(0, 2.8, 0):Lerp(V3(0.4, 1.6, 0), v), 45)
		else
			local v = seg(t, POP, 9)
			look(ctx.camera, V3(0, 3.4, 11):Lerp(V3(0, 3.0, 9), v), V3(0, 1.4, 0), 45)
		end
		if t > 0.3 and t < POP then
			ctx.text("me transformo en gatito \u{1F92B}")
		elseif t >= POP and t < POP + 1.2 then
			ctx.text("\u{2728} *pop* \u{2728}")
		else
			ctx.text(nil)
		end
	end,
}

-- ======================= 6. Mi luna, mi miau =======================
S.Luna = {
	cues = { { t = 4.6, s = "meow", v = 0.35 } },
	init = function(ctx)
		local cat = ctx.spawnCat("Cat")
		return { cat = cat }
	end,
	update = function(ctx, s, t)
		local c, st = s.cat, s.cat.state
		st.paws.FL, st.paws.FR, st.paws.BL, st.paws.BR = nil, nil, nil, nil
		st.pitch, st.lower, st.head = 0, 0, CFrame.identity
		st.breathe = 0
		local function lying()
			st.lower = 0.75
			st.pawLen = 1.0
			st.paws.FL = ANG(math.rad(85), 0, 0)
			st.paws.FR = ANG(math.rad(85), 0, 0)
			st.paws.BL = ANG(-math.rad(85), 0, 0)
			st.paws.BR = ANG(-math.rad(85), 0, 0)
			st.breathe = 0.035 * math.sin(t * 2.4)
			c:SetFace("sleep")
		end
		local cam = ctx.camera
		if t < 3 then
			-- A: dormida en el rayo de sol
			st.root = CF(-2.5, 0, -2.5) * ANG(0, PI + 0.15, 0)
			lying()
			st.head = ANG(-0.15, 0, 0.3)
			st.tailLift, st.tailSwing = 0.25, 0.6 + 0.1 * math.sin(t * 2)
			c:Apply()
			local u = prog(t, 0, 3)
			look(cam, V3(lerp(-1.6, -0.6, u), 3.8, 8.5), V3(-2.5, 0.9, -2.2), 45)
			ctx.text("mi luna \u{1F319}")
		elseif t < 6 then
			-- B: mirando por la ventana (de espaldas)
			st.root = CF(-8, 3.4, -9.0)
			st.pitch = 0.5
			c:SetFace("normal")
			st.head = ANG(0, 0.45 * math.sin((t - 3) * 1.6), 0) * ANG(0.15, 0, 0)
			st.tailLift, st.tailSwing = 0.6, 0.5 * math.sin(t * 2.2)
			c:Apply()
			local u = prog(t, 3, 6)
			look(cam, V3(lerp(-4.2, -5.6, u), 8.2, 5), V3(-8, 6.4, -11), 45)
			ctx.text("mi miau \u{1F408}")
		else
			-- C: hecha bolita en el sofa
			st.root = CF(9, 2.2, -5.9) * ANG(0, PI - 0.36, 0)
			lying()
			st.head = ANG(-0.25, 0, -0.25)
			st.tailLift, st.tailSwing = 0.15, 1.25
			c:Apply()
			local u = seg(t, 6, 9)
			look(cam, V3(6.2, 6.2, 3.5), V3(8.8, 2.8, -6.2), lerp(44, 34, u))
			ctx.text("\u{1F4A4}")
		end
		-- cortes suaves (fundido a negro)
		local f = 0
		for _, bnd in ipairs({ 0, 3, 6, 9 }) do
			f = math.max(f, 1 - math.abs(t - bnd) / 0.3)
		end
		ctx.fade(clamp01(f) * 0.95)
	end,
}

return S
