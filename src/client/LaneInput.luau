--!strict
-- Controles de carril (docs/contratos.md): A/← y D/→ en PC, deslizar a los lados fuera del móvil en táctil.
-- Solo pide "Left" o "Right" a quien lo arranca; el sistema de carriles decide si se puede y mueve el coche.
-- Todavía no lo usa el juego: hoy A/D giran el coche (Drive). Para probarlo solo, Config.LANE_INPUT_DEMO.
local ContextActionService = game:GetService("ContextActionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")

local Config = require(ReplicatedStorage.Shared.Config)
local LaneInputRules = require(script.Parent.LaneInputRules)

local LaneInput = {}

local ACTION = "ChangeLane"

-- ¿Hay alguna pieza del móvil del juego en ese punto de la pantalla?
local function isOnPhone(playerGui: PlayerGui, x: number, y: number): boolean
	local phone = playerGui:FindFirstChild("Phone")
	local body = if phone then phone:FindFirstChild("Body") else nil
	if not body then
		return false
	end
	for _, object in playerGui:GetGuiObjectsAtPosition(x, y) do
		if object == body or object:IsDescendantOf(body) then
			return true
		end
	end
	return false
end

-- Empieza a escuchar y llama a onIntent una vez por pulsación o deslizamiento. Devuelve la función que lo apaga.
function LaneInput.start(playerGui: PlayerGui, onIntent: (LaneInputRules.Intent) -> ()): () -> ()
	-- Prioridad alta y Sink: los controles por defecto de Roblox también usan estas teclas (← y → giran la cámara).
	-- No se usa InputAction, lo recomendado hoy: esos controles se quedan ← y → antes de que le lleguen (probado en Studio).
	local keys = table.clone(Config.LANE_LEFT_KEYS)
	table.move(Config.LANE_RIGHT_KEYS, 1, #Config.LANE_RIGHT_KEYS, #keys + 1, keys)
	ContextActionService:BindActionAtPriority(ACTION, function(_, state, input)
		local intent = LaneInputRules.fromKey(input.KeyCode, Config.LANE_LEFT_KEYS, Config.LANE_RIGHT_KEYS)
		if intent and state == Enum.UserInputState.Begin then
			onIntent(intent)
		end
		return Enum.ContextActionResult.Sink
	end, false, Enum.ContextActionPriority.High.Value, table.unpack(keys))

	local swipes = LaneInputRules.swipes(Config.SWIPE_MIN)
	local connections = {
		UserInputService.TouchStarted:Connect(function(touch)
			local at = touch.Position
			swipes.began(touch, at.X, at.Y, isOnPhone(playerGui, at.X, at.Y))
		end),
		UserInputService.TouchMoved:Connect(function(touch)
			local intent = swipes.moved(touch, touch.Position.X, touch.Position.Y)
			if intent then
				onIntent(intent)
			end
		end),
		UserInputService.TouchEnded:Connect(function(touch)
			swipes.ended(touch)
		end),
	}

	return function()
		ContextActionService:UnbindAction(ACTION)
		for _, connection in connections do
			connection:Disconnect()
		end
	end
end

return LaneInput
