--!nonstrict
-- BlockyFactory: personaje original tipo bloque (estilo R6 simple, NO es un avatar real).
-- state.root = CFrame en el suelo (frente -Z); state.crouch 0..1 = cuanto se agacha; state.shake = temblor.
local Blocky = {}
Blocky.__index = Blocky

local CF, V3, ANG = CFrame.new, Vector3.new, CFrame.Angles

local function mk(m, name, size, color, mat)
	local p = Instance.new("Part")
	p.Name = name
	p.Size = size
	p.Color = color
	p.Material = mat or Enum.Material.SmoothPlastic
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.CastShadow = false
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p.Parent = m
	return p
end

function Blocky.new(opts)
	opts = opts or {}
	local self = setmetatable({}, Blocky)
	local m = Instance.new("Model")
	m.Name = opts.name or "Blocky"
	self.Model = m
	local skin = opts.skin or Color3.fromRGB(240, 200, 150)
	local shirt = opts.shirt or Color3.fromRGB(70, 170, 160)
	local pants = opts.pants or Color3.fromRGB(60, 64, 90)
	local hair = opts.hair or Color3.fromRGB(90, 60, 40)
	local P = {}
	self.P = P
	P.Torso = mk(m, "Torso", V3(2, 2, 1), shirt)
	m.PrimaryPart = P.Torso
	P.Head = mk(m, "Head", V3(1.3, 1.3, 1.3), skin)
	P.Hair = mk(m, "Hair", V3(1.4, 0.4, 1.4), hair)
	P.HairBack = mk(m, "HairBack", V3(1.4, 0.9, 0.3), hair)
	P.EyeL = mk(m, "EyeL", V3(0.16, 0.26, 0.04), Color3.fromRGB(25, 25, 30))
	P.EyeR = mk(m, "EyeR", V3(0.16, 0.26, 0.04), Color3.fromRGB(25, 25, 30))
	P.Mouth = mk(m, "Mouth", V3(0.4, 0.07, 0.04), Color3.fromRGB(120, 50, 50))
	P.LArm = mk(m, "LArm", V3(1, 2, 1), skin)
	P.RArm = mk(m, "RArm", V3(1, 2, 1), skin)
	P.LSleeve = mk(m, "LSleeve", V3(1.04, 0.7, 1.04), shirt)
	P.RSleeve = mk(m, "RSleeve", V3(1.04, 0.7, 1.04), shirt)
	P.LLeg = mk(m, "LLeg", V3(1, 2, 1), pants)
	P.RLeg = mk(m, "RLeg", V3(1, 2, 1), pants)
	P.LShoe = mk(m, "LShoe", V3(1.04, 0.35, 1.1), Color3.fromRGB(240, 240, 240))
	P.RShoe = mk(m, "RShoe", V3(1.04, 0.35, 1.1), Color3.fromRGB(240, 240, 240))
	self.state = { root = CFrame.identity, crouch = 0, shake = 0, t = 0 }
	self:Apply()
	return self
end

function Blocky:Apply()
	local st, P = self.state, self.P
	local c = math.clamp(st.crouch or 0, 0, 1)
	local root = st.root
	if (st.shake or 0) > 0 then
		local t = st.t or os.clock()
		root = root * CF(math.sin(t * 70) * 0.06 * st.shake, 0, math.cos(t * 53) * 0.04 * st.shake)
	end
	-- piernas: rotan hacia delante desde la cadera, la cadera baja para que los pies sigan en el suelo
	local legA = c * math.rad(78)
	local hipY = 2 * math.cos(legA) + 0.05
	local lean = c * math.rad(28)
	local hip = CF(0, hipY, 0)
	for _, side in ipairs({ "L", "R" }) do
		local sx = side == "L" and -1 or 1
		local leg = hip * CF(sx * 0.5, 0, 0) * ANG(legA, 0, 0) * CF(0, -1, 0)
		P[side .. "Leg"].CFrame = root * leg
		P[side .. "Shoe"].CFrame = root * leg * CF(0, -0.85, -0.05)
	end
	-- torso inclinado hacia delante
	local torso = hip * ANG(-lean, 0, 0) * CF(0, 1, 0)
	P.Torso.CFrame = root * torso
	local head = torso * CF(0, 1, 0) * ANG(lean * 0.6, 0, 0) * CF(0, 0.65, 0)
	P.Head.CFrame = root * head
	P.Hair.CFrame = root * head * CF(0, 0.6, 0)
	P.HairBack.CFrame = root * head * CF(0, 0.25, 0.55)
	P.EyeL.CFrame = root * head * CF(-0.3, 0.12, -0.66)
	P.EyeR.CFrame = root * head * CF(0.3, 0.12, -0.66)
	P.Mouth.CFrame = root * head * CF(0, -0.3, -0.66)
	-- brazos: abrazan las rodillas al agacharse
	local armA = -c * math.rad(70)
	for _, side in ipairs({ "L", "R" }) do
		local sx = side == "L" and -1 or 1
		local arm = torso * CF(sx * 1.5, 0.75, 0) * ANG(-armA, 0, -sx * c * 0.25) * CF(0, -0.75, 0)
		P[side .. "Arm"].CFrame = root * arm
		P[side .. "Sleeve"].CFrame = root * arm * CF(0, 0.6, 0)
	end
end

function Blocky:SetVisible(v)
	for _, p in ipairs(self.Model:GetChildren()) do
		if p:IsA("BasePart") then
			p.Transparency = v and 0 or 1
		end
	end
end

function Blocky:Destroy()
	if self.Model then
		self.Model:Destroy()
	end
end

return Blocky
