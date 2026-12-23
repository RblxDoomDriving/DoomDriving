--!strict
-- Cliente de la escena de prueba: cámara detrás del jugador de mentira, su coche y un panel con botones.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Config = require(ReplicatedStorage.Shared.Config)
local Layout = require(ReplicatedStorage.Scene.Layout)

local command = ReplicatedStorage.Scene.Command :: RemoteEvent
local root = workspace:WaitForChild("World"):WaitForChild("FakePlayer") :: Part

local RED = Color3.fromRGB(200, 40, 40)
local HIT_COLOR = Color3.fromRGB(255, 220, 60)
local HIT_TIME = 0.6 -- segundos que el coche se queda en amarillo tras un choque
local CAMERA_OFFSET = Vector3.new(0, 24, -34)
local LOOK_AHEAD = Vector3.new(0, 0, 45)
local FOLLOW = 12 -- cuánto se corrige por segundo la diferencia con la posición del servidor
local JUMP = 40 -- a partir de estos studs no se corrige poco a poco: ha vuelto al inicio

-- Coche: bloques en fracciones de la caja de choque, como los obstáculos provisionales.
local car: { { part: Part, offset: Vector3 } } = {}
local function piece(size: Vector3, offset: Vector3, color: Color3): Part
	local part = Instance.new("Part")
	part.Anchored = true
	part.CanCollide = false
	part.CanQuery = false
	part.Size = size * root.Size
	part.Color = color
	part.TopSurface = Enum.SurfaceType.Smooth
	part.BottomSurface = Enum.SurfaceType.Smooth
	part.Parent = workspace
	table.insert(car, { part = part, offset = offset * root.Size })
	return part
end
local body = piece(Vector3.new(1, 0.45, 1), Vector3.new(0, -0.18, 0), RED)
piece(Vector3.new(0.8, 0.4, 0.5), Vector3.new(0, 0.24, -0.05), Color3.fromRGB(20, 26, 40))
for _, x in { -0.44, 0.44 } do
	for _, z in { -0.32, 0.32 } do
		piece(Vector3.new(0.14, 0.4, 0.14), Vector3.new(x, -0.3, z), Color3.fromRGB(25, 25, 25))
	end
end

-- Panel
local gui = Instance.new("ScreenGui")
gui.Name = "SceneGui"
gui.ResetOnSpawn = false

local function text(class: string, parent: Instance, content: string, size: UDim2): TextLabel
	local label = Instance.new(class) :: TextLabel
	label.Size = size
	label.BackgroundColor3 = Color3.fromRGB(45, 50, 65)
	label.BorderSizePixel = 0
	label.Font = Enum.Font.GothamMedium
	label.TextColor3 = Color3.new(1, 1, 1)
	label.TextSize = 16
	label.Text = content
	label.Parent = parent
	return label
end

local panel = Instance.new("Frame")
panel.Position = UDim2.fromOffset(12, 70)
panel.Size = UDim2.fromOffset(340, 0)
panel.AutomaticSize = Enum.AutomaticSize.Y
panel.BackgroundColor3 = Color3.fromRGB(20, 22, 30)
panel.BackgroundTransparency = 0.2
panel.BorderSizePixel = 0
panel.Parent = gui
local list = Instance.new("UIListLayout")
list.Padding = UDim.new(0, 6)
list.SortOrder = Enum.SortOrder.LayoutOrder
list.Parent = panel
local padding = Instance.new("UIPadding")
padding.PaddingTop, padding.PaddingBottom = UDim.new(0, 8), UDim.new(0, 8)
padding.PaddingLeft, padding.PaddingRight = UDim.new(0, 8), UDim.new(0, 8)
padding.Parent = panel

local rows = 0
-- Una fila con un título y sus botones. Cada botón manda su orden al servidor.
local function row(title: string, buttons: { { label: string, order: { any } } })
	rows += 1
	local frame = Instance.new("Frame")
	frame.BackgroundTransparency = 1
	frame.Size = UDim2.new(1, 0, 0, 32)
	frame.LayoutOrder = rows
	frame.Parent = panel
	local titleWidth = if title == "" then 0 else 0.42
	if title ~= "" then
		local label = text("TextLabel", frame, title, UDim2.fromScale(titleWidth, 1))
		label.BackgroundTransparency = 1
		label.TextXAlignment = Enum.TextXAlignment.Left
	end
	local width = (1 - titleWidth) / #buttons
	for i, info in buttons do
		local button = text("TextButton", frame, info.label, UDim2.new(width, -4, 1, 0)) :: any
		button.Position = UDim2.fromScale(titleWidth + (i - 1) * width, 0)
		button.Activated:Connect(function()
			command:FireServer(table.unpack(info.order))
		end)
	end
end

local status = text("TextLabel", panel, "", UDim2.new(1, 0, 0, 58))
status.BackgroundTransparency = 1
status.TextXAlignment = Enum.TextXAlignment.Left
row("Mi carril", { { label = "◀", order = { "Lane", -1 } }, { label = "▶", order = { "Lane", 1 } } })
for _, kind in Layout.KINDS do
	local buttons = {}
	for lane = 1, Config.LANE_COUNT do
		table.insert(buttons, { label = tostring(lane), order = { "Put", kind, lane } })
	end
	row(`Poner {kind}`, buttons)
end
for _, kind in Layout.CROSSERS do
	row(
		`Cruza {kind}`,
		{ { label = "◀", order = { "Cross", kind, -1 } }, { label = "▶", order = { "Cross", kind, 1 } } }
	)
end
row("", {
	{ label = "Pausa", order = { "Pause" } },
	{ label = "Quitar todo", order = { "Clear" } },
	{ label = "Reiniciar", order = { "Restart" } },
})
gui.Parent = Players.LocalPlayer:WaitForChild("PlayerGui")

local hitAt = -math.huge
root:GetAttributeChangedSignal("Hits"):Connect(function()
	hitAt = if root:GetAttribute("Hits") == 0 then -math.huge else os.clock()
end)

-- El servidor manda la posición menos veces por segundo de las que se dibuja: entre medias se calcula con la velocidad.
local shown = root.Position
RunService.PreRender:Connect(function(dt)
	local target = root.Position
	local speed = (root:GetAttribute("Speed") :: number?) or 0
	if not root:GetAttribute("Paused") then
		shown += Vector3.new(0, 0, speed * dt)
	end
	shown = if math.abs(target.Z - shown.Z) > JUMP then target else shown:Lerp(target, math.min(1, FOLLOW * dt))
	for _, p in car do
		p.part.CFrame = CFrame.new(shown + p.offset)
	end
	body.Color = if os.clock() - hitAt < HIT_TIME then HIT_COLOR else RED

	local camera = workspace.CurrentCamera
	camera.CameraType = Enum.CameraType.Scriptable
	local base = Vector3.new(0, 0, shown.Z)
	camera.CFrame = CFrame.lookAt(base + CAMERA_OFFSET, base + LOOK_AHEAD)

	local lastHit = root:GetAttribute("LastHit")
	status.Text = string.format(
		"Carril %d · %d studs/s · %d studs\nChoques: %d\n%s",
		root:GetAttribute("Lane") :: number,
		math.round(speed),
		math.floor((root:GetAttribute("Distance") :: number?) or 0),
		root:GetAttribute("Hits") :: number,
		if lastHit == "" then "Aún sin chocar" else `Último: {lastHit}`
	)
end)
