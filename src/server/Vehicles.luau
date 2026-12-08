--!strict
-- Coche del jugador: copia de la plantilla Racing de Roblox (ServerStorage.Templates.PlayerCar), con su
-- suspensión, freno de mano (Espacio) y scripts propios. Aquí se colocan, se ajustan sus atributos según las
-- mejoras y se apagan al perder. Sin nitro, sin salir del coche y sin cambiar de cámara (siempre primera persona).
local Players = game:GetService("Players")
local PhysicsService = game:GetService("PhysicsService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerStorage = game:GetService("ServerStorage")

local Stats = require(ReplicatedStorage.Shared.Stats)
local Tune = require(ReplicatedStorage.Shared.Tune)

local Vehicles = {}

local MPH = 3600 / 5280 -- studs/s -> mph: la plantilla cuenta 1 stud = 1 pie
local carStats: { [Model]: Stats.Computed } = setmetatable({}, { __mode = "k" }) :: any

local function template(): Model
	local templates = ServerStorage:FindFirstChild("Templates")
	local car = if templates then templates:FindFirstChild("PlayerCar") else nil
	assert(
		car and car:IsA("Model"),
		"[DoomDriving] Falta ServerStorage.Templates.PlayerCar (coche de la plantilla Racing)"
	)
	return car
end

function Vehicles.seatOf(car: Model): VehicleSeat?
	return car:FindFirstChild("DriverSeat") :: VehicleSeat?
end

-- Pone el coche sobre `ground` (posición en el asfalto, frente hacia LookVector) con las ruedas apoyadas.
function Vehicles.place(car: Model, ground: CFrame)
	car:PivotTo(ground)
	local box, size = car:GetBoundingBox()
	local bottom = box.Position.Y - size.Y / 2
	car:PivotTo(ground + Vector3.new(0, ground.Position.Y - bottom + 0.3, 0))
	for _, part in car:GetDescendants() do
		if part:IsA("BasePart") then
			part.AssemblyLinearVelocity = Vector3.zero
			part.AssemblyAngularVelocity = Vector3.zero
		end
	end
end

-- Velocidad punta (studs/s) que el servidor acepta.
function Vehicles.topSpeed(stats: Stats.Computed): number
	return stats.maxSpeed * Tune.v.CAR_SPEED_MULT
end

-- Mejoras y ajustes -> atributos de la plantilla (su Controller los lee al cambiar).
-- Sin vidas (atributo Disabled): velocidades casi 0, el coche frena. 0 exacto divide por cero en la plantilla.
function Vehicles.applyStats(car: Model, newStats: Stats.Computed?)
	local stats = newStats or carStats[car]
	if not stats then
		return
	end
	carStats[car] = stats
	local engine = car:FindFirstChild("Engine")
	local steering = car:FindFirstChild("Steering")
	local wheels = car:FindFirstChild("Wheels")
	if not engine or not steering or not wheels then
		return
	end
	local speed = stats.maxSpeed * Tune.v.CAR_SPEED_MULT
	local off = car:GetAttribute("Disabled") == true
	local mph = if off then 0.01 else speed * MPH
	car:SetAttribute("MaxSpeed", speed) -- para el FOV y las líneas de velocidad del cliente
	engine:SetAttribute("forwardMaxSpeed", mph)
	engine:SetAttribute("reverseMaxSpeed", if off then 0.01 else math.min(mph * 0.45, 30))
	engine:SetAttribute("nitroMaxSpeed", mph)
	engine:SetAttribute("nitroTime", 0) -- el nitro se gasta al instante: no existe
	engine:SetAttribute("acceleration", Tune.v.CAR_ACCEL)
	steering:SetAttribute("steeringReduction", math.max(0, Tune.v.CAR_STEER - stats.steerAssist))
	wheels:SetAttribute("staticFriction", Tune.v.CAR_GRIP)
	wheels:SetAttribute("kineticFriction", Tune.v.CAR_GRIP * 0.8)
end

-- Crea el coche de `player` sobre `ground`.
function Vehicles.spawn(player: Player, ground: CFrame, stats: Stats.Computed): Model
	local car = template():Clone()
	car.Name = `{player.Name}_Car`
	local chassis = car:FindFirstChild("Chassis") :: BasePart
	car.PrimaryPart = chassis
	chassis:AddTag("PlayerCar")
	car:SetAttribute("owner", player.UserId) -- plantilla: solo el dueño puede subirse
	car:SetAttribute("OwnerUserId", player.UserId)
	car:SetAttribute("Disabled", false)
	local inputs = car:FindFirstChild("Inputs")
	if inputs then
		-- Salir (E, que aquí es "like"), nitro y cambiar de cámara: a teclas que nadie pulsa
		inputs:SetAttribute("keyboardExitKeyCode", Enum.KeyCode.F13)
		inputs:SetAttribute("keyboardNitroKeyCode", Enum.KeyCode.F14)
		inputs:SetAttribute("keyboardCycleCameraModeKeyCode", Enum.KeyCode.F15)
		for _, name in { "gamepadExitKeyCode", "gamepadNitroKeyCode", "gamepadCycleCameraModeKeyCode" } do
			inputs:SetAttribute(name, Enum.KeyCode.Unknown)
		end
	end
	-- Teclado de la plantilla -> el nuestro (volante y palanca con ratón; A/D quedan para el móvil)
	local inputModule = car:FindFirstChild("Input", true)
	local original = if inputModule then inputModule:FindFirstChild("KeyboardAndMouse") else nil
	if inputModule and original then
		local replacement = (ReplicatedStorage.Shared.CarKeyboard :: ModuleScript):Clone()
		replacement.Name = "KeyboardAndMouse"
		original:Destroy()
		replacement.Parent = inputModule
	end
	local color = Color3.fromHSV(math.random(), 0.8, 0.95)
	for _, part in car:GetDescendants() do
		if part:IsA("BasePart") then
			part.CollisionGroup = "Car"
			if part:HasTag("Recolor") then
				part.Color = color
			end
		end
	end
	Vehicles.applyStats(car, stats)
	car:GetAttributeChangedSignal("Disabled"):Connect(function()
		Vehicles.applyStats(car)
	end)

	Vehicles.place(car, ground)
	car.Parent = workspace
	-- El cliente simula su coche (sin lag); el servidor solo valida resultados.
	if chassis:CanSetNetworkOwnership() then
		chassis:SetNetworkOwner(player)
	end
	return car
end

-- Grupos de colisión de la plantilla: el personaje no choca con los coches (va sentado dentro) y las
-- piezas del coche no chocan entre sí (ruedas contra guardabarros).
function Vehicles.start()
	for _, name in { "Car", "Character" } do
		pcall(PhysicsService.RegisterCollisionGroup, PhysicsService, name)
	end
	PhysicsService:CollisionGroupSetCollidable("Car", "Car", false)
	PhysicsService:CollisionGroupSetCollidable("Character", "Character", false)
	PhysicsService:CollisionGroupSetCollidable("Car", "Character", false)

	local function onCharacter(character: Model)
		for _, d in character:GetDescendants() do
			if d:IsA("BasePart") then
				d.CollisionGroup = "Character"
			end
		end
		character.DescendantAdded:Connect(function(d)
			if d:IsA("BasePart") then
				d.CollisionGroup = "Character"
			end
		end)
	end
	local function onPlayer(player: Player)
		player.CharacterAdded:Connect(onCharacter)
		if player.Character then
			onCharacter(player.Character)
		end
	end
	Players.PlayerAdded:Connect(onPlayer)
	for _, player in Players:GetPlayers() do
		onPlayer(player)
	end
end

return Vehicles
