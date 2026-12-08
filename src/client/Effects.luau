--!strict
-- Sensación de velocidad: el campo de visión se abre al acelerar, líneas de velocidad en los bordes
-- y temblor de cámara (golpes y velocidad alta).
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Tune = require(ReplicatedStorage.Shared.Tune)

local Effects = {}

local LINES = 18
local shakeAmount = 0
local shake = 0
local speed = 0
local maxSpeed = 100

function Effects.shake(amount: number)
	shakeAmount = math.max(shakeAmount, amount)
end

-- Velocidad actual del coche (studs/s), para el HUD.
function Effects.speed(): number
	return speed
end

function Effects.start(playerGui: PlayerGui)
	local player = Players.LocalPlayer
	local gui = Instance.new("ScreenGui")
	gui.Name = "SpeedLines"
	gui.ResetOnSpawn = false
	gui.IgnoreGuiInset = true
	gui.DisplayOrder = -1 -- por debajo del HUD y del móvil
	local lines = {}
	for i = 1, LINES do
		local line = Instance.new("Frame")
		line.AnchorPoint = Vector2.new(0.5, 0.5)
		line.BackgroundColor3 = Color3.new(1, 1, 1)
		line.BorderSizePixel = 0
		line.BackgroundTransparency = 1
		line.Parent = gui
		lines[i] = line
	end
	gui.Parent = playerGui

	RunService.RenderStepped:Connect(function(dt)
		local character = player.Character
		local humanoid = if character then character:FindFirstChildOfClass("Humanoid") else nil
		local seat = if humanoid then humanoid.SeatPart else nil
		local car = if seat then seat.Parent else nil
		local root = if car and car:IsA("Model") then car.PrimaryPart else nil
		if root and car then
			local v = root.AssemblyLinearVelocity
			speed = Vector3.new(v.X, 0, v.Z).Magnitude
			maxSpeed = (car:GetAttribute("MaxSpeed") or 100) :: number
		else
			speed = 0
		end
		local intensity = math.clamp((speed - maxSpeed * 0.45) / (maxSpeed * 0.55), 0, 1)

		local camera = workspace.CurrentCamera
		local fov = 70 + (Tune.v.FOV_MAX - 70) * math.clamp(speed / maxSpeed, 0, 1)
		camera.FieldOfView += (fov - camera.FieldOfView) * math.min(dt * 6, 1)

		-- Líneas: cada frame en un ángulo nuevo, desde el borde hacia fuera
		for _, line in lines do
			if intensity <= 0 then
				line.BackgroundTransparency = 1
			else
				local angle = math.random() * math.pi * 2
				local radius = 0.38 + math.random() * 0.12
				line.Position = UDim2.fromScale(0.5 + math.cos(angle) * radius, 0.5 + math.sin(angle) * radius * 1.4)
				line.Size = UDim2.new(0, 2, 0.08 + intensity * 0.12, 0)
				line.Rotation = math.deg(angle) + 90
				line.BackgroundTransparency = 1 - intensity * 0.55
			end
		end

		shakeAmount = math.max(0, shakeAmount - dt * 2.5)
		shake = shakeAmount + intensity * 0.04
	end)

	-- Temblor (golpes + vibración suave a alta velocidad): después de la cámara del coche, que la
	-- coloca cada frame (CameraOffset no sirve con su cámara Scriptable).
	RunService:BindToRenderStep("DoomShake", Enum.RenderPriority.Camera.Value + 1, function()
		local camera = workspace.CurrentCamera
		if shake > 0.001 and camera.CameraType == Enum.CameraType.Scriptable then
			camera.CFrame *= CFrame.new((math.random() - 0.5) * shake, (math.random() - 0.5) * shake, 0)
		end
	end)
end

return Effects
