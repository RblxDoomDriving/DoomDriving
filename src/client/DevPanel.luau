--!strict
-- DEV (temporal): panel F2 para cambiar valores en vivo mientras se prueba en Studio. "Copiar a Config"
-- escribe en Output las líneas para pegar en shared/Config.luau. Para quitarlo, ver shared/Tune.luau.
local ContextActionService = game:GetService("ContextActionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Config = require(ReplicatedStorage.Shared.Config)
local Tune = require(ReplicatedStorage.Shared.Tune)

local DevPanel = {}

local function fmt(n: number): string
	return string.format("%g", math.round(n * 1000) / 1000)
end

local function button(parent: Instance, text: string, size: UDim2, pos: UDim2): TextButton
	local b = Instance.new("TextButton")
	b.Size = size
	b.Position = pos
	b.Text = text
	b.Font = Enum.Font.GothamBold
	b.TextScaled = true
	b.TextColor3 = Color3.new(1, 1, 1)
	b.BackgroundColor3 = Color3.fromRGB(60, 60, 80)
	b.Parent = parent
	return b
end

function DevPanel.start(playerGui: PlayerGui)
	if not RunService:IsStudio() then
		return
	end
	local remote = ReplicatedStorage:WaitForChild("Remotes"):WaitForChild("DevTune", 10) :: RemoteEvent?

	local gui = Instance.new("ScreenGui")
	gui.Name = "DevPanel"
	gui.ResetOnSpawn = false
	gui.DisplayOrder = 50
	gui.Enabled = false
	local frame = Instance.new("Frame")
	frame.Size = UDim2.fromOffset(340, 470)
	frame.Position = UDim2.new(1, -350, 0.5, -235)
	frame.BackgroundColor3 = Color3.fromRGB(20, 20, 28)
	frame.BackgroundTransparency = 0.1
	frame.Parent = gui
	local title = Instance.new("TextLabel")
	title.Size = UDim2.new(1, 0, 0, 26)
	title.BackgroundTransparency = 1
	title.Text = `DEV  [{Config.DEV_KEY.Name}]  (solo Studio)`
	title.Font = Enum.Font.GothamBold
	title.TextScaled = true
	title.TextColor3 = Color3.fromRGB(255, 210, 60)
	title.Parent = frame

	local list = Instance.new("ScrollingFrame")
	list.Size = UDim2.new(1, -10, 1, -70)
	list.Position = UDim2.fromOffset(5, 28)
	list.BackgroundTransparency = 1
	list.ScrollBarThickness = 6
	list.AutomaticCanvasSize = Enum.AutomaticSize.Y
	list.CanvasSize = UDim2.new()
	list.Parent = frame
	local layout = Instance.new("UIListLayout")
	layout.Padding = UDim.new(0, 3)
	layout.Parent = list

	for _, def in Tune.DEFS do
		local row = Instance.new("Frame")
		row.Size = UDim2.new(1, -8, 0, 24)
		row.BackgroundTransparency = 1
		row.Parent = list
		local label = Instance.new("TextLabel")
		label.Size = UDim2.new(0.55, 0, 1, 0)
		label.BackgroundTransparency = 1
		label.Text = def.label
		label.TextXAlignment = Enum.TextXAlignment.Left
		label.Font = Enum.Font.Gotham
		label.TextScaled = true
		label.TextColor3 = if def.server then Color3.new(1, 1, 1) else Color3.fromRGB(150, 220, 255)
		label.Parent = row
		local box = Instance.new("TextBox")
		box.Size = UDim2.new(0.21, 0, 1, 0)
		box.Position = UDim2.new(0.62, 0, 0, 0)
		box.Font = Enum.Font.Code
		box.TextScaled = true
		box.TextColor3 = Color3.new(1, 1, 1)
		box.BackgroundColor3 = Color3.fromRGB(40, 40, 52)
		box.ClearTextOnFocus = false
		box.Parent = row

		local function set(value: number)
			value = math.clamp(math.round(value / def.step) * def.step, def.min, def.max)
			Tune.v[def.key] = value
			box.Text = fmt(value)
			if def.server and remote then
				remote:FireServer(def.key, value)
			end
		end
		box.Text = fmt(Tune.v[def.key])
		box.FocusLost:Connect(function()
			set(tonumber(box.Text) or Tune.v[def.key])
		end)
		button(row, "-", UDim2.new(0.07, 0, 1, 0), UDim2.new(0.55, 0, 0, 0)).Activated:Connect(function()
			set(Tune.v[def.key] - def.step)
		end)
		button(row, "+", UDim2.new(0.07, 0, 1, 0), UDim2.new(0.85, 0, 0, 0)).Activated:Connect(function()
			set(Tune.v[def.key] + def.step)
		end)
	end

	local copy = button(frame, "Copiar a Config (Output)", UDim2.new(1, -10, 0, 34), UDim2.new(0, 5, 1, -39))
	copy.BackgroundColor3 = Color3.fromRGB(40, 120, 70)
	copy.Modal = true -- libera el ratón mientras el panel está abierto
	copy.Activated:Connect(function()
		local lines = { "[DoomDriving] Valores para shared/Config.luau:" }
		for _, def in Tune.DEFS do
			table.insert(lines, `\t{def.key} = {fmt(Tune.v[def.key])},`)
		end
		print(table.concat(lines, "\n"))
	end)
	gui.Parent = playerGui

	ContextActionService:BindAction("DevPanel", function(_, state)
		if state == Enum.UserInputState.Begin then
			gui.Enabled = not gui.Enabled
		end
		return Enum.ContextActionResult.Sink
	end, false, Config.DEV_KEY)
end

return DevPanel
