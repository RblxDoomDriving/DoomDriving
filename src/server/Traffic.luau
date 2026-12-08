--!strict
-- Tráfico y peatones, simulados en el servidor.
-- Coches NPC: física real (LinearVelocity + AlignOrientation), siguen su carril, respetan semáforos,
-- guardan distancia y frenan si un jugador está delante. Al final del carril esperan a que ningún jugador
-- mire (lejos) y reaparecen al principio.
-- Peatones: personajes R15 de Roblox que cruzan por los pasos de cebra cuando su semáforo está en rojo para los coches.
local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local ServerStorage = game:GetService("ServerStorage")

local Config = require(ReplicatedStorage.Shared.Config)
local Tune = require(ReplicatedStorage.Shared.Tune)
local City = require(script.Parent.City)

local Traffic = {}

type Car = {
	model: Model,
	root: BasePart,
	lane: City.Lane,
	vmax: number,
	v: number,
	s: number,
	lv: LinearVelocity,
}
type Ped = {
	model: Model,
	humanoid: Humanoid,
	root: BasePart,
	crossing: City.Crossing,
	atB: boolean,
	walking: boolean,
	knockedAt: number?,
}

local CAR_COLORS = {
	Color3.fromRGB(230, 230, 235),
	Color3.fromRGB(30, 30, 35),
	Color3.fromRGB(40, 90, 200),
	Color3.fromRGB(240, 200, 30),
	Color3.fromRGB(40, 160, 90),
	Color3.fromRGB(150, 150, 160),
	Color3.fromRGB(200, 90, 30),
}
local SKIN = {
	Color3.fromRGB(255, 220, 190),
	Color3.fromRGB(230, 180, 140),
	Color3.fromRGB(180, 120, 80),
	Color3.fromRGB(120, 80, 50),
	Color3.fromRGB(80, 55, 40),
}
local CLOTHES = {
	Color3.fromRGB(200, 40, 60),
	Color3.fromRGB(30, 60, 140),
	Color3.fromRGB(240, 240, 240),
	Color3.fromRGB(30, 30, 30),
	Color3.fromRGB(60, 140, 80),
	Color3.fromRGB(250, 170, 40),
	Color3.fromRGB(150, 80, 180),
}
local LIGHT_COLORS = {
	green = Color3.fromRGB(0, 255, 100),
	yellow = Color3.fromRGB(255, 200, 0),
	red = Color3.fromRGB(255, 40, 40),
}
local WALK_ANIMATION = "rbxassetid://507777826" -- caminar R15 por defecto de Roblox
local UNSEEN = 160 -- studs: más lejos de todos los jugadores, un coche puede reaparecer sin que se note
local carLength = 13 -- largo del coche NPC (el del modelo de Templates.NpcCar si existe)
local carSize = Vector3.new(6.5, 2.2, 13)

local function carY(): number
	return City.GROUND_Y + carSize.Y / 2 + 0.05
end

local rng = Random.new(Config.CITY_SEED + 1)
local cars: { Car } = {}
local laneCars: { [City.Lane]: { Car } } = {}
local t0 = os.clock()

-- "green" | "yellow" | "red" para el tráfico del eje indicado en el instante t.
function Traffic.lightState(isX: boolean, t: number, cycleOverride: number?): string
	local cycle = cycleOverride or Tune.v.LIGHT_CYCLE
	local tau = t % (2 * cycle)
	local phase = tau % cycle
	local greenIsX = tau >= cycle
	if phase < Config.ALL_RED or greenIsX ~= isX then
		return "red"
	end
	return if phase > cycle - 2 then "yellow" else "green"
end

function Traffic.now(): number
	return os.clock() - t0
end

do -- Self-check del semáforo: nunca verde en los dos ejes a la vez
	for t = 0, 2 * Config.LIGHT_CYCLE, 0.25 do
		assert(
			not (
					Traffic.lightState(true, t, Config.LIGHT_CYCLE) ~= "red"
					and Traffic.lightState(false, t, Config.LIGHT_CYCLE) ~= "red"
				),
			"semáforo abierto en los dos ejes"
		)
	end
end

local function weld(a: BasePart, b: BasePart)
	local w = Instance.new("WeldConstraint")
	w.Part0 = a
	w.Part1 = b
	w.Parent = b
end

-- Carrocería: modelo de ServerStorage.Templates.NpcCar si existe (Toolbox/Blender), si no, de piezas.
local function buildBody(model: Model, root: BasePart, cf: CFrame)
	local templates = ServerStorage:FindFirstChild("Templates")
	local template = if templates then templates:FindFirstChild("NpcCar") else nil
	if template and template:IsA("Model") then
		local visual = template:Clone()
		-- Los modelos de la Toolbox pueden traer scripts maliciosos: fuera todo lo que no sea visual.
		for _, d in visual:GetDescendants() do
			if
				d:IsA("BaseScript")
				or d:IsA("ModuleScript")
				or d:IsA("Constraint")
				or d:IsA("JointInstance")
				or d:IsA("Seat")
				or d:IsA("VehicleSeat")
				or d:IsA("ProximityPrompt")
			then
				d:Destroy()
			end
		end
		-- Centrar el modelo sobre la caja física y apoyarlo en el suelo (el frente del modelo debe ser -Z)
		visual:PivotTo(cf)
		local box, size = visual:GetBoundingBox()
		local bottom = cf.Position.Y - root.Size.Y / 2
		visual:PivotTo(visual:GetPivot() + Vector3.new(cf.X - box.X, bottom - (box.Y - size.Y / 2), cf.Z - box.Z))
		for _, d in visual:GetDescendants() do
			if d:IsA("BasePart") then
				d.Anchored = false
				d.CanCollide = false
				d.CanQuery = false
				d.Massless = true
				weld(root, d)
			end
		end
		visual.Parent = model
		root.Transparency = 1
		return
	end

	local function piece(name: string, size: Vector3, offset: CFrame, color: Color3, material: Enum.Material): Part
		local p = Instance.new("Part")
		p.Name = name
		p.Size = size
		p.CFrame = cf * offset
		p.Color = color
		p.Material = material
		p.CanCollide = false
		p.CanQuery = false
		p.Massless = true
		p.CastShadow = false
		p.Parent = model
		weld(root, p)
		return p
	end
	piece("Cabin", Vector3.new(5.8, 2.1, 6.5), CFrame.new(0, 2.1, 0.8), Color3.fromRGB(20, 26, 40), Enum.Material.Glass)
	for _, x in { -1, 1 } do
		for _, z in { -1, 1 } do
			local wheel = piece(
				"Wheel",
				Vector3.new(1.2, 2.6, 2.6),
				CFrame.new(x * 3, -0.4, z * 4.2),
				Color3.new(0.05, 0.05, 0.05),
				Enum.Material.SmoothPlastic
			)
			wheel.Shape = Enum.PartType.Cylinder
		end
		piece(
			"Headlight",
			Vector3.new(1.4, 0.5, 0.15),
			CFrame.new(x * 2.2, 0.3, -6.55),
			Color3.new(1, 1, 0.9),
			Enum.Material.Neon
		)
		piece(
			"Taillight",
			Vector3.new(1.4, 0.5, 0.15),
			CFrame.new(x * 2.2, 0.3, 6.55),
			Color3.new(1, 0.1, 0.1),
			Enum.Material.Neon
		)
	end
end

local function spawnCar(lane: City.Lane, s: number)
	local pos = lane.start + lane.dir * s + Vector3.new(0, carY(), 0)
	local cf = CFrame.lookAt(pos, pos + lane.dir)
	local model = Instance.new("Model")
	model.Name = "NpcCar"
	local root = Instance.new("Part")
	root.Name = "Body"
	root.Size = carSize
	root.CFrame = cf
	root.Color = CAR_COLORS[rng:NextInteger(1, #CAR_COLORS)]
	root.Material = Enum.Material.SmoothPlastic
	root.CustomPhysicalProperties = PhysicalProperties.new(1, 0, 0, 100, 1) -- sin fricción: se desliza
	root.Parent = model
	model.PrimaryPart = root
	buildBody(model, root, cf)

	local att = Instance.new("Attachment")
	att.Parent = root
	local lv = Instance.new("LinearVelocity")
	lv.Attachment0 = att
	lv.RelativeTo = Enum.ActuatorRelativeTo.World
	lv.VelocityConstraintMode = Enum.VelocityConstraintMode.Plane -- solo horizontal: la gravedad sigue actuando
	lv.PrimaryTangentAxis = Vector3.xAxis
	lv.SecondaryTangentAxis = Vector3.zAxis
	lv.MaxForce = 2e5
	lv.Parent = root
	local ao = Instance.new("AlignOrientation")
	ao.Mode = Enum.OrientationAlignmentMode.OneAttachment
	ao.Attachment0 = att
	ao.CFrame = CFrame.lookAt(Vector3.zero, lane.dir)
	ao.MaxTorque = 1e6
	ao.Responsiveness = 30
	ao.Parent = root

	for _, d in model:GetDescendants() do
		if d:IsA("BasePart") then
			d.CollisionGroup = "NpcCar"
		end
	end
	model:AddTag("NpcCar")
	model.Parent = workspace
	root:SetNetworkOwner(nil) -- el servidor lo mueve; si no, Roblox se lo daría al jugador cercano

	local vmax = rng:NextNumber(Config.NPC_SPEED[1], Config.NPC_SPEED[2])
	local car: Car = { model = model, root = root, lane = lane, vmax = vmax, v = vmax, s = s, lv = lv }
	table.insert(cars, car)
	table.insert(laneCars[lane], car)
end

local function resetCar(car: Car, s: number)
	local pos = car.lane.start + car.lane.dir * s + Vector3.new(0, carY(), 0)
	car.model:PivotTo(CFrame.lookAt(pos, pos + car.lane.dir))
	car.root.AssemblyLinearVelocity = car.lane.dir * car.v
	car.root.AssemblyAngularVelocity = Vector3.zero
end

local function unseen(pos: Vector3, players: { Vector3 }): boolean
	for _, p in players do
		if (p - pos).Magnitude < UNSEEN then
			return false
		end
	end
	return true
end

local function updateLane(list: { Car }, t: number, dt: number, obstacles: { Vector3 })
	for _, car in list do
		car.s = (car.root.Position - car.lane.start):Dot(car.lane.dir)
	end
	table.sort(list, function(a, b)
		return a.s < b.s
	end)

	for k, car in list do
		local lane = car.lane
		-- Distancia al coche de delante (el primero sigue al último: el carril es un circuito)
		local gap = math.huge
		if #list > 1 then
			gap = (list[k % #list + 1].s - car.s) % lane.length
		end
		-- Jugadores en este carril, delante
		for _, p in obstacles do
			local rel = p - lane.start
			if math.abs(rel:Dot(lane.right)) < carSize.X / 2 + 4 then -- media anchura del NPC + medio coche del jugador
				local g = (rel:Dot(lane.dir) - car.s) % lane.length
				if g < gap then
					gap = g
				end
			end
		end
		local limit = gap - (carLength + 3)
		-- Semáforo: parar en la próxima línea de stop si no está en verde
		local state = Traffic.lightState(lane.isX, t)
		if state ~= "green" then
			for _, stop in lane.stops do
				local d = stop - car.s
				if d >= -1 then
					if d < 70 and not (state == "yellow" and d < 10) then
						limit = math.min(limit, d)
					end
					break
				end
			end
		end

		local target = math.clamp(limit * 1.2, 0, car.vmax * Tune.v.NPC_SPEED_MULT)
		car.v += math.clamp(target - car.v, -45 * dt, 14 * dt)
		local lat = (car.root.Position - lane.start):Dot(lane.right)
		local vel = lane.dir * car.v - lane.right * (lat * 3)
		car.lv.PlaneVelocity = Vector2.new(vel.X, vel.Z)

		-- Fin del carril: reaparecer al principio si nadie lo ve; recolocar si un golpe lo sacó del carril o lo volcó
		local pos = car.root.Position
		if car.s > lane.length - 8 then
			local first = list[1]
			local startPos = lane.start + lane.dir * 12
			if (first == car or first.s > 40) and unseen(pos, obstacles) and unseen(startPos, obstacles) then
				resetCar(car, 12)
			else
				car.v = 0 -- espera al final (parece que espera en el cruce) hasta que haya hueco y nadie mire
			end
		elseif math.abs(lat) > 16 or pos.Y < City.GROUND_Y - 10 or car.root.CFrame.UpVector.Y < 0.5 then
			resetCar(car, math.clamp(car.s, 12, lane.length - 20))
		end
	end
end

local function buildPed(): (Model?, Humanoid?)
	local desc = Instance.new("HumanoidDescription")
	local skin = SKIN[rng:NextInteger(1, #SKIN)]
	local pants = CLOTHES[rng:NextInteger(1, #CLOTHES)]
	desc.HeadColor = skin
	desc.LeftArmColor = skin
	desc.RightArmColor = skin
	desc.TorsoColor = CLOTHES[rng:NextInteger(1, #CLOTHES)]
	desc.LeftLegColor = pants
	desc.RightLegColor = pants
	local ok, model = pcall(function()
		return Players:CreateHumanoidModelFromDescription(desc, Enum.HumanoidRigType.R15)
	end)
	if not ok or not model then
		warn("[DoomDriving] No se pudo crear un peatón:", model)
		return nil, nil
	end
	local humanoid = model:FindFirstChildOfClass("Humanoid") :: Humanoid
	humanoid.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None
	humanoid.WalkSpeed = Config.PED_SPEED * rng:NextNumber(0.8, 1.2)
	model.Name = "Peaton"
	for _, d in model:GetDescendants() do
		if d:IsA("BasePart") then
			d.CollisionGroup = "Ped"
		end
	end
	model:AddTag("Pedestrian")

	-- Animación de caminar (las animaciones de Roblox se pueden usar en cualquier juego)
	local animator = humanoid:FindFirstChildOfClass("Animator") or Instance.new("Animator")
	animator.Parent = humanoid
	local animation = Instance.new("Animation")
	animation.AnimationId = WALK_ANIMATION
	local loaded, track = pcall(function()
		return (animator :: Animator):LoadAnimation(animation)
	end)
	if loaded and track then
		humanoid.Running:Connect(function(speed)
			if speed > 1 and not track.IsPlaying then
				track:Play()
			elseif speed <= 1 and track.IsPlaying then
				track:Stop()
			end
		end)
	end
	return model, humanoid
end

local function placePed(ped: Ped)
	local base = if ped.atB then ped.crossing.b else ped.crossing.a
	ped.model:PivotTo(CFrame.new(base + Vector3.new(0, 3.2, 0)))
	ped.root.AssemblyLinearVelocity = Vector3.zero
	ped.root.AssemblyAngularVelocity = Vector3.zero
end

local function spawnPed(crossing: City.Crossing, atB: boolean)
	local model, humanoid = buildPed()
	if not model or not humanoid then
		return
	end
	local root = model:FindFirstChild("HumanoidRootPart") :: BasePart
	local ped: Ped = {
		model = model,
		humanoid = humanoid,
		root = root,
		crossing = crossing,
		atB = atB,
		walking = false,
		knockedAt = nil,
	}
	model.Parent = workspace
	placePed(ped)
	root:SetNetworkOwner(nil)
	return ped
end

local function updatePeds(peds: { Ped })
	local t = Traffic.now()
	local now = os.clock()
	for _, ped in peds do
		local c = ped.crossing
		local target = if ped.atB then c.a else c.b
		local flat = Vector3.new(ped.root.Position.X, 0, ped.root.Position.Z)
		local state = ped.humanoid:GetState()
		local fallen = state == Enum.HumanoidStateType.FallingDown
			or state == Enum.HumanoidStateType.Ragdoll
			or state == Enum.HumanoidStateType.Physics
		local offPath = (flat - Vector3.new((c.a.X + c.b.X) / 2, 0, (c.a.Z + c.b.Z) / 2)).Magnitude > Config.ROAD

		if fallen or offPath or ped.root.Position.Y < City.GROUND_Y - 5 then
			ped.knockedAt = ped.knockedAt or now
			if now - (ped.knockedAt :: number) > 4 then -- tras un atropello, vuelve a su esquina
				ped.knockedAt = nil
				ped.walking = false
				placePed(ped)
				ped.humanoid:ChangeState(Enum.HumanoidStateType.GettingUp)
			end
		elseif ped.walking then
			if (flat - Vector3.new(target.X, 0, target.Z)).Magnitude < 2.5 then
				ped.walking = false
				ped.atB = not ped.atB
			else
				ped.humanoid:MoveTo(target)
			end
		else
			-- Cruzan cuando los coches de su calle están en rojo y queda tiempo de sobra
			local phase = t % Tune.v.LIGHT_CYCLE
			local safe = Traffic.lightState(not c.roadIsX, t) == "green" and phase < Tune.v.LIGHT_CYCLE * 0.5
			if safe and rng:NextNumber() < 0.5 then
				ped.walking = true
				ped.humanoid:MoveTo(target)
			end
		end
	end
end

function Traffic.start(layout: City.Layout)
	local templates = ServerStorage:FindFirstChild("Templates")
	local template = if templates then templates:FindFirstChild("NpcCar") else nil
	if template and template:IsA("Model") then
		local _, size = template:GetBoundingBox()
		carSize = Vector3.new(size.X * 0.9, 2.2, size.Z * 0.95)
		carLength = carSize.Z
	end
	-- Config.NPC_CARS coches repartidos por carriles al azar (algunos carriles quedan vacíos)
	local order = table.clone(layout.lanes)
	rng:Shuffle(order)
	local count: { [City.Lane]: number } = {}
	for i = 1, Config.NPC_CARS do
		local lane = order[(i - 1) % #order + 1]
		count[lane] = (count[lane] or 0) + 1
	end
	for _, lane in layout.lanes do
		laneCars[lane] = {}
		local n = count[lane] or 0
		local spacing = lane.length / math.max(n, 1)
		for i = 0, n - 1 do
			spawnCar(lane, 20 + i * spacing + rng:NextNumber(0, spacing * 0.5))
		end
	end

	local peds: { Ped } = {}
	for _, crossing in layout.crossings do
		for _, atB in { false, true } do
			task.spawn(function()
				local ped = spawnPed(crossing, atB)
				if ped then
					table.insert(peds, ped)
				end
			end)
		end
	end

	local lastLight: { [boolean]: string } = {}
	RunService.Heartbeat:Connect(function(dt)
		local t = Traffic.now()
		-- Semáforos: recolorear solo cuando cambian
		for _, isX in { true, false } do
			local state = Traffic.lightState(isX, t)
			if lastLight[isX] ~= state then
				lastLight[isX] = state
				for _, light in layout.lights do
					if light.isX == isX then
						light.part.Color = LIGHT_COLORS[state]
					end
				end
			end
		end

		local obstacles: { Vector3 } = {}
		for _, root in CollectionService:GetTagged("PlayerCar") do
			if root:IsA("BasePart") then
				table.insert(obstacles, root.Position)
			end
		end
		for _, list in laneCars do
			updateLane(list, t, dt, obstacles)
		end
	end)

	task.spawn(function()
		while true do
			task.wait(0.3)
			updatePeds(peds)
		end
	end)
end

-- Raíces de los coches NPC (para los casi-choques).
function Traffic.carRoots(): { BasePart }
	local list = table.create(#cars)
	for _, car in cars do
		table.insert(list, car.root)
	end
	return list
end

return Traffic
