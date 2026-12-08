--!strict
-- shortcut: coche provisional de bloques y constraints, sin suspensión; se sustituye por el modelo de Blender.
-- Ruedas traseras con motor (HingeConstraint Motor), delanteras con dirección (Servo). El cliente las mueve (Drive).
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)

local Vehicles = {}

local R = Config.WHEEL_RADIUS
local WHEEL_GRIP = PhysicalProperties.new(0.7, 2, 0, 100, 1)
local UPRIGHT = CFrame.Angles(0, 0, math.rad(90)) -- gira el eje de la attachment de X a Y (eje de dirección)

-- Posición local de cada rueda. El frente del coche es -Z local (LookVector).
local WHEELS = {
	{ name = "FL", offset = Vector3.new(-5, -1, -5), front = true },
	{ name = "FR", offset = Vector3.new(5, -1, -5), front = true },
	{ name = "RL", offset = Vector3.new(-5, -1, 5), front = false },
	{ name = "RR", offset = Vector3.new(5, -1, 5), front = false },
}

local function newPart(model: Model, name: string, size: Vector3, cf: CFrame, color: Color3): Part
	local p = Instance.new("Part")
	p.Name = name
	p.Size = size
	p.CFrame = cf
	p.Color = color
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p.Parent = model
	return p
end

local function attach(part: BasePart, cf: CFrame): Attachment
	local a = Instance.new("Attachment")
	a.CFrame = cf
	a.Parent = part
	return a
end

local function hinge(model: Model, name: string, a0: Attachment, a1: Attachment): HingeConstraint
	local h = Instance.new("HingeConstraint")
	h.Name = name
	h.Attachment0 = a0
	h.Attachment1 = a1
	h.Parent = model
	return h
end

-- Crea el coche de `player` con las ruedas apoyadas en `ground` y el frente hacia ground.LookVector.
function Vehicles.spawn(player: Player, ground: CFrame): Model
	local model = Instance.new("Model")
	model.Name = `{player.Name}_Car`
	model:SetAttribute("OwnerUserId", player.UserId)

	local base = ground * CFrame.new(0, R + 1.5, 0)
	local chassis = newPart(model, "Chassis", Vector3.new(8, 1.5, 14), base, Color3.fromRGB(200, 40, 40))
	model.PrimaryPart = chassis

	local seat = Instance.new("VehicleSeat")
	seat.Name = "Seat"
	seat.Size = Vector3.new(2, 1, 2)
	seat.HeadsUpDisplay = false -- su velocímetro no lee nuestra velocidad
	seat.CFrame = base * CFrame.new(-1.5, 1.25, 0) -- conductor a la izquierda
	seat.Parent = model
	local weld = Instance.new("WeldConstraint")
	weld.Part0 = chassis
	weld.Part1 = seat
	weld.Parent = seat

	-- Giro arcade: el cliente fija la velocidad de giro; también frena vuelcos y cabeceos.
	local yaw = Instance.new("AngularVelocity")
	yaw.Name = "Yaw"
	yaw.Attachment0 = attach(chassis, CFrame.identity)
	yaw.RelativeTo = Enum.ActuatorRelativeTo.World
	yaw.MaxTorque = Config.TURN_TORQUE
	yaw.AngularVelocity = Vector3.zero
	yaw.Parent = model

	for _, w in WHEELS do
		local at = CFrame.new(w.offset)
		local wheel =
			newPart(model, `Wheel{w.name}`, Vector3.new(1.5, R * 2, R * 2), base * at, Color3.new(0.1, 0.1, 0.1))
		wheel.Shape = Enum.PartType.Cylinder -- el eje del cilindro es X: gira como una rueda
		wheel.CustomPhysicalProperties = WHEEL_GRIP
		local wheelAtt = attach(wheel, CFrame.identity)

		if w.front then
			-- Mangueta invisible: gira en vertical (dirección) y la rueda gira libre sobre ella.
			local knuckle = newPart(model, `Knuckle{w.name}`, Vector3.one, base * at, Color3.new())
			knuckle.Transparency = 1
			knuckle.CanCollide = false
			local steer = hinge(model, `Steer{w.name}`, attach(chassis, at * UPRIGHT), attach(knuckle, UPRIGHT))
			steer.ActuatorType = Enum.ActuatorType.Servo
			steer.ServoMaxTorque = 50000
			steer.AngularSpeed = 8
			hinge(model, `Axle{w.name}`, attach(knuckle, CFrame.identity), wheelAtt)
		else
			local motor = hinge(model, `Motor{w.name}`, attach(chassis, at), wheelAtt)
			motor.ActuatorType = Enum.ActuatorType.Motor
			motor.MotorMaxTorque = Config.COAST_TORQUE
			motor.MotorMaxAcceleration = Config.MOTOR_ACCEL
		end
	end

	model.Parent = workspace
	-- El cliente simula su coche (sin lag); el servidor solo valida resultados.
	for _, part in model:GetDescendants() do
		if part:IsA("BasePart") and part:CanSetNetworkOwnership() then
			part:SetNetworkOwner(player)
		end
	end
	return model
end

return Vehicles
