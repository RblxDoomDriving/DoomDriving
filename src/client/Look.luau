--!strict
-- Mirar alrededor dentro del coche: mantener clic derecho y mover el ratón gira la cabeza (con límites).
-- Se aplica encima de la cámara interior de la plantilla del coche, justo después de que ella la coloque.
-- Al soltar, el ratón vuelve a quedar libre para el volante, la palanca y el móvil.
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

local Look = {}

local SENSITIVITY = 0.004 -- radianes por píxel
local MAX_YAW = math.rad(110)
local MIN_PITCH, MAX_PITCH = math.rad(-50), math.rad(40)

function Look.start()
	local yaw, pitch = 0, 0
	local looking = false

	UserInputService.InputBegan:Connect(function(input, processed)
		if not processed and input.UserInputType == Enum.UserInputType.MouseButton2 then
			looking = true
			UserInputService.MouseBehavior = Enum.MouseBehavior.LockCurrentPosition
		end
	end)
	UserInputService.InputEnded:Connect(function(input)
		if input.UserInputType == Enum.UserInputType.MouseButton2 and looking then
			looking = false
			UserInputService.MouseBehavior = Enum.MouseBehavior.Default
		end
	end)
	UserInputService.InputChanged:Connect(function(input)
		if looking and input.UserInputType == Enum.UserInputType.MouseMovement then
			yaw = math.clamp(yaw - input.Delta.X * SENSITIVITY, -MAX_YAW, MAX_YAW)
			pitch = math.clamp(pitch - input.Delta.Y * SENSITIVITY, MIN_PITCH, MAX_PITCH)
		end
	end)

	RunService:BindToRenderStep("DoomLook", Enum.RenderPriority.Camera.Value + 2, function()
		local camera = workspace.CurrentCamera
		-- Solo dentro del coche (cámara de la plantilla); fuera, la cámara normal de Roblox ya deja mirar
		if camera.CameraType ~= Enum.CameraType.Scriptable then
			yaw, pitch = 0, 0
			return
		end
		camera.CFrame *= CFrame.Angles(0, yaw, 0) * CFrame.Angles(pitch, 0, 0)
	end)
end

return Look
