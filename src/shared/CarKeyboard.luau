--!strict
-- Sustituto del módulo KeyboardAndMouse de la plantilla del coche (Vehicles lo copia dentro de cada coche, en
-- Scripts.Client.Input). La plantilla leía W/A/S/D; aquí el acelerador y el volante salen de lo que escribe
-- client/Drive (atributos driveThrottle/driveSteer de Inputs): volante y palanca con el ratón, A/D libres
-- para el móvil. Mantiene el freno de mano (Espacio). No se usa desde ReplicatedStorage: solo copiado.
local ContextActionService = game:GetService("ContextActionService")

local input = script.Parent :: Instance
local scripts = (input.Parent :: Instance).Parent :: Instance -- Input -> Client -> Scripts -> coche
local inputs = (scripts.Parent :: Instance):FindFirstChild("Inputs") :: Instance
local handBrakeHandler = require(input:FindFirstChild("handBrakeHandler") :: ModuleScript) :: any

local BIND_NAME = "DoomHandBrake"

local KeyboardAndMouse = {}

function KeyboardAndMouse:getThrottleAndSteering(): (number, number)
	local throttle = inputs:GetAttribute("driveThrottle")
	local steer = inputs:GetAttribute("driveSteer")
	return (if type(throttle) == "number" then throttle else 0), (if type(steer) == "number" then steer else 0)
end

function KeyboardAndMouse:enable()
	ContextActionService:BindAction(BIND_NAME, handBrakeHandler, false, Enum.KeyCode.Space)
end

function KeyboardAndMouse:disable()
	ContextActionService:UnbindAction(BIND_NAME)
end

return KeyboardAndMouse
