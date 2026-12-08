--!strict
-- Mueve las ruedas del coche en el que vas sentado. El cliente simula su coche (sin lag);
-- el servidor valida checkpoints y velocidad.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Config = require(ReplicatedStorage.Shared.Config)

local Drive = {}

function Drive.start()
	local player = Players.LocalPlayer
	RunService.Heartbeat:Connect(function()
		local character = player.Character
		local humanoid = if character then character:FindFirstChildOfClass("Humanoid") else nil
		local seat = if humanoid then humanoid.SeatPart else nil
		if not seat or not seat:IsA("VehicleSeat") or not seat.Parent then
			return
		end

		local throttle = seat.ThrottleFloat
		local spin = Config.DRIVE_SIGN * throttle * Config.MAX_SPEED / Config.WHEEL_RADIUS
		local torque = if throttle == 0 then Config.COAST_TORQUE else Config.MOTOR_TORQUE
		local steer = Config.STEER_SIGN * seat.SteerFloat * Config.MAX_STEER
		-- Parado no gira; marcha atrás el giro se invierte, como un coche real.
		local chassis = (seat.Parent :: Model).PrimaryPart
		local forwardSpeed = if chassis then chassis.CFrame.LookVector:Dot(chassis.AssemblyLinearVelocity) else 0
		local grip = math.clamp(forwardSpeed / Config.TURN_FULL_SPEED, -1, 1)
		if chassis and seat.SteerFloat ~= 0 then
			-- Giro arcade: se fija solo el giro vertical; inclinación y cabeceo siguen siendo física.
			local av = chassis.AssemblyAngularVelocity
			chassis.AssemblyAngularVelocity = Vector3.new(av.X, -seat.SteerFloat * Config.TURN_RATE * grip, av.Z)
		end
		for _, child in seat.Parent:GetChildren() do
			if child:IsA("HingeConstraint") then
				if child.ActuatorType == Enum.ActuatorType.Motor then
					child.AngularVelocity = spin
					child.MotorMaxTorque = torque
				elseif child.ActuatorType == Enum.ActuatorType.Servo then
					child.TargetAngle = steer
				end
			end
		end
	end)
end

return Drive
