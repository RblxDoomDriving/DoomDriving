--!strict
-- Móvil en la mano izquierda con un feed tipo TikTok (un post a pantalla completa).
-- Subirlo emborrona la carretera. shortcut: los likes solo se cuentan en el cliente; en la Fase 2
-- afectarán a la carretera y entonces el servidor tendrá que validarlos.
local ContextActionService = game:GetService("ContextActionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")

local Config = require(ReplicatedStorage.Shared.Config)

local Phone = {}

-- shortcut: posts de prueba hasta tener contenido real.
local POSTS = {
	{ user = "@gymbro_420", text = "Día de pierna 🦵", color = Color3.fromRGB(255, 80, 120) },
	{ user = "@chef.rapido", text = "Receta en 15 segundos", color = Color3.fromRGB(255, 170, 40) },
	{ user = "@gatitos", text = "Mi gato vs el pepino", color = Color3.fromRGB(90, 200, 120) },
	{ user = "@crypto.king", text = "Esta moneda va a x100", color = Color3.fromRGB(80, 140, 255) },
	{ user = "@dance.daily", text = "Nuevo trend 💃", color = Color3.fromRGB(180, 90, 255) },
}

-- Abajo a la izquierda asomando; subido, entero en el lado izquierdo.
local LOWERED = UDim2.fromScale(0.04, 1.45)
local RAISED = UDim2.fromScale(0.06, 0.97)
local TWEEN = TweenInfo.new(0.25, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
local SWIPE_MIN = 40 -- píxeles

local function label(parent: Instance, text: string, y: number, height: number): TextLabel
	local l = Instance.new("TextLabel")
	l.BackgroundTransparency = 1
	l.Position = UDim2.fromScale(0.06, y)
	l.Size = UDim2.fromScale(0.88, height)
	l.Font = Enum.Font.GothamBold
	l.TextColor3 = Color3.new(1, 1, 1)
	l.TextScaled = true
	l.TextXAlignment = Enum.TextXAlignment.Left
	l.Text = text
	l.Parent = parent
	return l
end

local function round(parent: Instance, radius: number)
	local c = Instance.new("UICorner")
	c.CornerRadius = UDim.new(radius, 0)
	c.Parent = parent
end

function Phone.start(playerGui: PlayerGui)
	local gui = Instance.new("ScreenGui")
	gui.Name = "Phone"
	gui.ResetOnSpawn = false
	gui.IgnoreGuiInset = true

	local body = Instance.new("Frame")
	body.Name = "Body"
	body.AnchorPoint = Vector2.new(0, 1)
	body.Position = LOWERED
	body.Size = UDim2.fromScale(0.3, 0.7)
	body.BackgroundColor3 = Color3.fromRGB(15, 15, 15)
	body.Parent = gui
	round(body, 0.08)
	local aspect = Instance.new("UIAspectRatioConstraint")
	aspect.AspectRatio = 0.5
	aspect.Parent = body

	-- Botón para recibir toques y swipes en móvil.
	local screen = Instance.new("TextButton")
	screen.Name = "Screen"
	screen.AutoButtonColor = false
	screen.Text = ""
	screen.Position = UDim2.fromScale(0.05, 0.03)
	screen.Size = UDim2.fromScale(0.9, 0.94)
	screen.Parent = body
	round(screen, 0.06)

	local user = label(screen, "", 0.78, 0.05)
	local caption = label(screen, "", 0.84, 0.05)
	caption.Font = Enum.Font.Gotham
	local heart = Instance.new("TextButton")
	heart.BackgroundTransparency = 1
	heart.Position = UDim2.fromScale(0.7, 0.55)
	heart.Size = UDim2.fromScale(0.26, 0.12)
	heart.Font = Enum.Font.GothamBold
	heart.TextColor3 = Color3.new(1, 1, 1)
	heart.TextScaled = true
	heart.Parent = screen

	local blur = Instance.new("BlurEffect") -- solo afecta al mundo 3D, no a la interfaz
	blur.Size = 0
	blur.Parent = workspace.CurrentCamera

	local raised = false
	local current = 1
	local liked: { [number]: boolean } = {}
	local likeCounts: { number } = {}
	for i in POSTS do
		likeCounts[i] = math.random(100, 50000)
	end

	local function render()
		local post = POSTS[current]
		screen.BackgroundColor3 = post.color
		user.Text = post.user
		caption.Text = post.text
		local isLiked = liked[current] == true
		heart.Text = `{if isLiked then "❤️" else "🤍"}\n{likeCounts[current] + (if isLiked then 1 else 0)}`
	end

	local function scroll(direction: number)
		current = (current - 1 + direction) % #POSTS + 1
		render()
	end

	local function toggleLike()
		liked[current] = not liked[current]
		render()
	end

	local function setRaised(value: boolean)
		raised = value
		TweenService:Create(body, TWEEN, { Position = if value then RAISED else LOWERED }):Play()
		TweenService:Create(blur, TWEEN, { Size = if value then Config.PHONE_BLUR else 0 }):Play()
	end

	ContextActionService:BindAction("TogglePhone", function(_, state)
		if state == Enum.UserInputState.Begin then
			setRaised(not raised)
		end
		return Enum.ContextActionResult.Sink
	end, true, Config.PHONE_KEY, Enum.KeyCode.ButtonY)
	ContextActionService:SetTitle("TogglePhone", "📱")

	-- En primera persona el ratón está bloqueado: el like en PC va con tecla.
	ContextActionService:BindAction("Like", function(_, state)
		if state == Enum.UserInputState.Begin and raised then
			toggleLike()
		end
		return Enum.ContextActionResult.Pass
	end, false, Config.LIKE_KEY, Enum.KeyCode.ButtonX)
	heart.Activated:Connect(toggleLike)

	UserInputService.InputChanged:Connect(function(input)
		if raised and input.UserInputType == Enum.UserInputType.MouseWheel then
			scroll(if input.Position.Z > 0 then -1 else 1)
		end
	end)

	local swipeStartY: number? = nil
	screen.InputBegan:Connect(function(input)
		if input.UserInputType == Enum.UserInputType.Touch then
			swipeStartY = input.Position.Y
		end
	end)
	screen.InputEnded:Connect(function(input)
		if input.UserInputType ~= Enum.UserInputType.Touch or not swipeStartY then
			return
		end
		local dy = input.Position.Y - swipeStartY
		swipeStartY = nil
		if raised and math.abs(dy) > SWIPE_MIN then
			scroll(if dy < 0 then 1 else -1) -- deslizar hacia arriba = siguiente
		end
	end)

	render()
	gui.Parent = playerGui
end

return Phone
