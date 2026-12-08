--!strict
-- El móvil es lo principal del juego: un feed tipo TikTok en la mano izquierda, subido desde el principio.
-- Cada vídeo visto entero (WATCH_TIME s con el móvil subido) da puntos; los pedidos de reparto llegan aquí.
-- Subido, el móvil se acerca y la carretera se desenfoca mucho; bajarlo (F) deja ver la calle pero no puntúa.
-- A/D o la rueda del ratón pasan de vídeo; E da like. En táctil: tocar para subir/bajar y deslizar.
-- Likes y vídeos vistos se envían al servidor, que decide si cuentan.
local ContextActionService = game:GetService("ContextActionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")

local Config = require(ReplicatedStorage.Shared.Config)
local Tune = require(ReplicatedStorage.Shared.Tune)

local Phone = {}

-- shortcut: vídeos de prueba (degradado + emoji animado) hasta tener contenido real.
local POSTS = {
	{
		user = "@gymbro_420",
		text = "Día de pierna, no me sigas",
		emoji = "🏋️",
		a = Color3.fromRGB(255, 80, 120),
		b = Color3.fromRGB(120, 20, 60),
	},
	{
		user = "@chef.rapido",
		text = "Receta en 15 segundos 🍝",
		emoji = "🍝",
		a = Color3.fromRGB(255, 170, 40),
		b = Color3.fromRGB(160, 60, 20),
	},
	{
		user = "@gatitos",
		text = "Mi gato vs el pepino",
		emoji = "🐱",
		a = Color3.fromRGB(90, 200, 120),
		b = Color3.fromRGB(20, 90, 60),
	},
	{
		user = "@crypto.king",
		text = "Esta moneda va a x100 📈",
		emoji = "🚀",
		a = Color3.fromRGB(80, 140, 255),
		b = Color3.fromRGB(20, 30, 90),
	},
	{
		user = "@dance.daily",
		text = "Nuevo trend, ¿lo intentas?",
		emoji = "💃",
		a = Color3.fromRGB(180, 90, 255),
		b = Color3.fromRGB(60, 20, 110),
	},
	{
		user = "@prank.tv",
		text = "Broma a mi abuela 😂",
		emoji = "😂",
		a = Color3.fromRGB(255, 120, 60),
		b = Color3.fromRGB(120, 40, 20),
	},
	{
		user = "@motivacion",
		text = "Levántate a las 5am",
		emoji = "⏰",
		a = Color3.fromRGB(90, 90, 110),
		b = Color3.fromRGB(20, 20, 30),
	},
	{
		user = "@asmr.zone",
		text = "Cortando jabón (sonido ON)",
		emoji = "🧼",
		a = Color3.fromRGB(120, 220, 220),
		b = Color3.fromRGB(30, 90, 110),
	},
	{
		user = "@futbol.clips",
		text = "Golazo de chilena ⚽",
		emoji = "⚽",
		a = Color3.fromRGB(40, 170, 80),
		b = Color3.fromRGB(10, 60, 30),
	},
	{
		user = "@lifehacks",
		text = "Truco que nadie conoce",
		emoji = "💡",
		a = Color3.fromRGB(240, 220, 60),
		b = Color3.fromRGB(130, 90, 10),
	},
	{
		user = "@perritos",
		text = "Cuando digo 'paseo' 🐶",
		emoji = "🐶",
		a = Color3.fromRGB(255, 200, 150),
		b = Color3.fromRGB(150, 90, 50),
	},
	{
		user = "@gamer.pro",
		text = "1 vs 5 sin morir",
		emoji = "🎮",
		a = Color3.fromRGB(60, 240, 200),
		b = Color3.fromRGB(20, 60, 90),
	},
}

-- Subido: entero, recto, a la izquierda. Bajado: asomando abajo, inclinado como en la mano.
local RAISED = UDim2.fromScale(0.19, 0.98)
local LOWERED = UDim2.fromScale(0.17, 1.4)
local LOWERED_TILT = -8
local TWEEN = TweenInfo.new(0.25, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
local SLIDE = TweenInfo.new(0.22, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
local SWIPE_MIN = 40 -- píxeles
local TOUCH = UserInputService.TouchEnabled and not UserInputService.KeyboardEnabled

local orderLabel: TextLabel? = nil
local notify: (() -> ())? = nil

local function label(parent: Instance, text: string, pos: UDim2, size: UDim2): TextLabel
	local l = Instance.new("TextLabel")
	l.BackgroundTransparency = 1
	l.Position = pos
	l.Size = size
	l.Font = Enum.Font.GothamBold
	l.TextColor3 = Color3.new(1, 1, 1)
	l.TextScaled = true
	l.TextXAlignment = Enum.TextXAlignment.Left
	l.TextStrokeTransparency = 0.6
	l.Text = text
	l.Parent = parent
	return l
end

local function round(parent: Instance, radius: number)
	local c = Instance.new("UICorner")
	c.CornerRadius = UDim.new(radius, 0)
	c.Parent = parent
end

local function shortCount(n: number): string
	if n >= 1000000 then
		return string.format("%.1fM", n / 1000000)
	elseif n >= 1000 then
		return string.format("%.1fK", n / 1000)
	end
	return tostring(n)
end

-- Pedido actual, fijado arriba de la pantalla del móvil. Al cambiar, el móvil vibra.
function Phone.setOrder(text: string)
	if orderLabel then
		orderLabel.Text = text
	end
	if notify then
		notify()
	end
end

function Phone.start(playerGui: PlayerGui, onLike: () -> (), onWatch: () -> ())
	local gui = Instance.new("ScreenGui")
	gui.Name = "Phone"
	gui.ResetOnSpawn = false
	gui.IgnoreGuiInset = true
	gui.DisplayOrder = 3

	local body = Instance.new("Frame")
	body.Name = "Body"
	body.AnchorPoint = Vector2.new(0.5, 1)
	body.Position = RAISED
	body.Size = UDim2.fromScale(0.5, 0.92) -- el alto manda (92 % de pantalla); el ancho lo fija el aspect ratio
	body.BackgroundColor3 = Color3.fromRGB(15, 15, 15)
	body.Parent = gui
	round(body, 0.08)
	local aspect = Instance.new("UIAspectRatioConstraint")
	aspect.AspectRatio = 0.5
	aspect.Parent = body
	local zoom = Instance.new("UIScale") -- subido: un poco más cerca, como cuando miras el móvil de verdad
	zoom.Scale = 1.06
	zoom.Parent = body

	-- Pantalla (botón: recibe toques y swipes en táctil); recorta el vídeo al deslizar
	local screen = Instance.new("TextButton")
	screen.Name = "Screen"
	screen.AutoButtonColor = false
	screen.Text = ""
	screen.ClipsDescendants = true
	screen.BackgroundColor3 = Color3.new(0, 0, 0)
	screen.Position = UDim2.fromScale(0.04, 0.025)
	screen.Size = UDim2.fromScale(0.92, 0.95)
	screen.Parent = body
	round(screen, 0.06)

	-- Vídeo: todo lo que cambia al pasar va en `content`, que se desliza
	local content = Instance.new("Frame")
	content.Size = UDim2.fromScale(1, 1)
	content.BorderSizePixel = 0
	content.BackgroundColor3 = Color3.new(1, 1, 1)
	content.Parent = screen
	local gradient = Instance.new("UIGradient")
	gradient.Rotation = 90
	gradient.Parent = content
	local emoji = label(content, "", UDim2.fromScale(0.5, 0.42), UDim2.fromScale(0.55, 0.28))
	emoji.AnchorPoint = Vector2.new(0.5, 0.5)
	emoji.TextXAlignment = Enum.TextXAlignment.Center
	emoji.TextStrokeTransparency = 1
	local user = label(content, "", UDim2.fromScale(0.05, 0.76), UDim2.fromScale(0.7, 0.045))
	local caption = label(content, "", UDim2.fromScale(0.05, 0.81), UDim2.fromScale(0.75, 0.04))
	caption.Font = Enum.Font.Gotham
	local music = label(content, "♫ sonido original", UDim2.fromScale(0.05, 0.86), UDim2.fromScale(0.6, 0.03))
	music.Font = Enum.Font.Gotham

	-- Columna derecha: like (botón), comentarios, compartir
	local heart = Instance.new("TextButton")
	heart.BackgroundTransparency = 1
	heart.Position = UDim2.fromScale(0.78, 0.5)
	heart.Size = UDim2.fromScale(0.2, 0.09)
	heart.Font = Enum.Font.GothamBold
	heart.TextColor3 = Color3.new(1, 1, 1)
	heart.TextScaled = true
	heart.Parent = screen
	local comments = label(screen, "", UDim2.fromScale(0.78, 0.6), UDim2.fromScale(0.2, 0.08))
	comments.TextXAlignment = Enum.TextXAlignment.Center
	local share = label(screen, "↗\nCompartir", UDim2.fromScale(0.78, 0.69), UDim2.fromScale(0.2, 0.07))
	share.TextXAlignment = Enum.TextXAlignment.Center

	-- Arriba: pestañas y pedido de reparto
	local tabs = label(screen, "Siguiendo   Para ti", UDim2.fromScale(0.2, 0.035), UDim2.fromScale(0.6, 0.035))
	tabs.TextXAlignment = Enum.TextXAlignment.Center
	local order = label(screen, "📦 Esperando pedido…", UDim2.fromScale(0.05, 0.085), UDim2.fromScale(0.9, 0.05))
	order.BackgroundTransparency = 0.3
	order.BackgroundColor3 = Color3.new(0, 0, 0)
	order.TextXAlignment = Enum.TextXAlignment.Center
	round(order, 0.4)
	orderLabel = order

	-- Abajo: barra de progreso (llena = vídeo visto) y barra de navegación
	local progressBack = Instance.new("Frame")
	progressBack.BackgroundColor3 = Color3.new(0, 0, 0)
	progressBack.BackgroundTransparency = 0.5
	progressBack.BorderSizePixel = 0
	progressBack.Position = UDim2.fromScale(0, 0.915)
	progressBack.Size = UDim2.fromScale(1, 0.012)
	progressBack.Parent = screen
	local progress = Instance.new("Frame")
	progress.BackgroundColor3 = Color3.new(1, 1, 1)
	progress.BorderSizePixel = 0
	progress.Size = UDim2.fromScale(0, 1)
	progress.Parent = progressBack
	local nav = label(screen, "🏠    🔍    ➕    💬    👤", UDim2.fromScale(0, 0.93), UDim2.fromScale(1, 0.06))
	nav.TextXAlignment = Enum.TextXAlignment.Center
	nav.BackgroundTransparency = 0.2
	nav.BackgroundColor3 = Color3.new(0, 0, 0)
	local notch = Instance.new("Frame")
	notch.BackgroundColor3 = Color3.new(0, 0, 0)
	notch.Position = UDim2.fromScale(0.35, 0.008)
	notch.Size = UDim2.fromScale(0.3, 0.022)
	notch.Parent = screen
	round(notch, 1)

	local hint = label(
		gui,
		if TOUCH then "Toca el móvil" else `[{Config.PHONE_KEY.Name}] Subir el móvil`,
		UDim2.fromScale(0.17, 0.9),
		UDim2.fromScale(0.3, 0.035)
	)
	hint.AnchorPoint = Vector2.new(0.5, 1)
	hint.TextXAlignment = Enum.TextXAlignment.Center
	hint.Visible = false
	local keys = label(
		gui,
		if TOUCH then "Desliza para pasar" else "[A/D] pasar   [E] like   [F] bajar   [Clic der.] mirar",
		UDim2.fromScale(0.19, 0.995),
		UDim2.fromScale(0.25, 0.025)
	)
	keys.AnchorPoint = Vector2.new(0.5, 1)
	keys.TextXAlignment = Enum.TextXAlignment.Center

	local blur = Instance.new("BlurEffect") -- solo afecta al mundo 3D, no a la interfaz
	blur.Size = Tune.v.PHONE_BLUR
	blur.Parent = workspace.CurrentCamera

	local raised = true
	local video = 1 -- número de vídeo del feed (infinito)
	local watched = 0 -- segundos vistos del vídeo actual
	local counted = false -- el vídeo actual ya contó como visto
	local liked: { [number]: boolean } = {}
	local likeCount = math.random(1000, 900000)
	local commentCount = math.random(10, 9000)

	local function post()
		return POSTS[(video - 1) % #POSTS + 1]
	end

	local function render()
		local p = post()
		gradient.Color = ColorSequence.new(p.a, p.b)
		emoji.Text = p.emoji
		user.Text = p.user
		caption.Text = p.text
		local isLiked = liked[video] == true
		heart.Text = `{if isLiked then "❤️" else "🤍"}\n{shortCount(likeCount + (if isLiked then 1 else 0))}`
		comments.Text = `💬\n{shortCount(commentCount)}`
		progress.Size = UDim2.fromScale(math.clamp(watched / Config.WATCH_TIME, 0, 1), 1)
	end

	local function scroll(direction: number)
		if video + direction < 1 then
			return
		end
		video += direction
		watched = 0
		counted = false
		likeCount = math.random(1000, 900000)
		commentCount = math.random(10, 9000)
		render()
		-- El vídeo nuevo entra deslizando desde abajo (o desde arriba si vuelves atrás)
		content.Position = UDim2.fromScale(0, direction)
		TweenService:Create(content, SLIDE, { Position = UDim2.fromScale(0, 0) }):Play()
	end

	local function toggleLike()
		if not liked[video] then
			onLike() -- el servidor da monedas solo si vas conduciendo (y con un ritmo máximo)
		end
		liked[video] = not liked[video]
		render()
		local pop = TweenService:Create(heart, TweenInfo.new(0.15, Enum.EasingStyle.Back), {
			Size = UDim2.fromScale(0.24, 0.11),
		})
		pop:Play()
		pop.Completed:Connect(function()
			heart.Size = UDim2.fromScale(0.2, 0.09)
		end)
	end

	local function setRaised(value: boolean)
		raised = value
		hint.Visible = not value
		keys.Visible = value
		TweenService:Create(body, TWEEN, {
			Position = if value then RAISED else LOWERED,
			Rotation = if value then 0 else LOWERED_TILT,
		}):Play()
		TweenService:Create(blur, TWEEN, { Size = if value then Tune.v.PHONE_BLUR else 0 }):Play()
		TweenService:Create(zoom, TWEEN, { Scale = if value then 1.06 else 0.95 }):Play()
	end

	-- Notificación: el móvil vibra un momento
	notify = function()
		for i = 1, 6 do
			task.delay(i * 0.05, function()
				body.Rotation = (if raised then 0 else LOWERED_TILT) + (if i % 2 == 0 then 3 else -3)
			end)
		end
		task.delay(0.35, function()
			body.Rotation = if raised then 0 else LOWERED_TILT
		end)
	end

	RunService.RenderStepped:Connect(function(dt)
		-- El vídeo "se reproduce": el emoji se mueve
		local t = os.clock()
		emoji.Rotation = math.sin(t * 3) * 12
		emoji.Size = UDim2.fromScale(0.55 + math.sin(t * 5) * 0.04, 0.28 + math.sin(t * 5) * 0.02)
		if raised and not counted then
			watched += dt
			if watched >= Config.WATCH_TIME then
				counted = true
				onWatch()
			end
			render()
		end
	end)

	local function bind(name: string, began: () -> (), ...: Enum.KeyCode | Enum.UserInputType)
		ContextActionService:BindAction(name, function(_, state)
			if state == Enum.UserInputState.Begin then
				began()
			end
			return Enum.ContextActionResult.Pass
		end, false, ...)
	end
	bind("TogglePhone", function()
		setRaised(not raised)
	end, Config.PHONE_KEY, Enum.KeyCode.ButtonY)
	bind("PhonePrev", function()
		if raised then
			scroll(-1)
		end
	end, Enum.KeyCode.A, Enum.KeyCode.DPadLeft)
	bind("PhoneNext", function()
		if raised then
			scroll(1)
		end
	end, Enum.KeyCode.D, Enum.KeyCode.DPadRight)
	bind("Like", function()
		if raised then
			toggleLike()
		end
	end, Config.LIKE_KEY, Enum.KeyCode.ButtonX)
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
		elseif math.abs(dy) <= SWIPE_MIN then
			setRaised(not raised) -- toque: subir o bajar el móvil
		end
	end)

	render()
	gui.Parent = playerGui
end

return Phone
