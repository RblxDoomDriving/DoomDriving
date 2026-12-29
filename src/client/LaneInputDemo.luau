--!strict
-- Solo desarrollo (Config.LANE_INPUT_DEMO): sistema de carriles de mentira para probar LaneInput en Studio, en PC
-- y en el emulador táctil. Enseña en pantalla el carril pedido; no mueve el coche. Se borra al llegar DOO-29.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)
local LaneInput = require(script.Parent.LaneInput)

return function(playerGui: PlayerGui)
	local gui = Instance.new("ScreenGui")
	gui.Name = "LaneInputDemo"
	gui.ResetOnSpawn = false
	local label = Instance.new("TextLabel")
	label.AnchorPoint = Vector2.new(0.5, 0)
	label.Position = UDim2.fromScale(0.5, 0.18)
	label.Size = UDim2.fromScale(0.5, 0.08)
	label.BackgroundTransparency = 1
	label.Font = Enum.Font.GothamBold
	label.TextColor3 = Color3.new(1, 1, 1)
	label.TextStrokeTransparency = 0.4
	label.TextScaled = true
	label.Parent = gui

	local lane = Config.LANE_START
	local function show(text: string)
		label.Text = `{text} · carril {lane} de {Config.LANE_COUNT}`
	end
	show("Prueba de controles")
	gui.Parent = playerGui

	LaneInput.start(playerGui, function(intent)
		-- El carril 1 es el de la izquierda; en los bordes el gesto no hace nada.
		lane = math.clamp(lane + (if intent == "Left" then -1 else 1), 1, Config.LANE_COUNT)
		show(if intent == "Left" then "Izquierda" else "Derecha")
		print(`[LaneInputDemo] {intent}: carril {lane}`)
	end)
end
