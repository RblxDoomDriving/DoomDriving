--!strict
-- Móvil en la mano izquierda con un feed tipo TikTok (un clip a pantalla completa).
-- Los clips son escenas 3D animadas en bucle (ReplicatedStorage.Shared.TikTokFeed); solo suenan
-- con el móvil subido. Subirlo emborrona la carretera. shortcut: los likes solo se cuentan en el
-- cliente; en la Fase 2 afectarán a la carretera y entonces el servidor tendrá que validarlos.
local ContentProvider = game:GetService("ContentProvider")
local ContextActionService = game:GetService("ContextActionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")

local PhoneRules = require(script.Parent.PhoneRules)
local UIIcons = require(script.Parent.UIIcons)
local ClipPlayer = require(ReplicatedStorage.Shared.TikTokFeed.ClipPlayer)
local Clips = require(ReplicatedStorage.Shared.TikTokFeed.Clips)
local Config = require(ReplicatedStorage.Shared.Config)

local Phone = {}

-- Bajado: medio móvil abajo a la izquierda, inclinado como en la mano. Subido: entero y recto.
local LOWERED = UDim2.fromScale(0.03, 1.3)
local RAISED = UDim2.fromScale(0.04, 0.96)
local LOWERED_TILT = -8
local TWEEN = TweenInfo.new(0.25, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
local SWIPE_MIN = 40 -- píxeles

local function label(parent: Instance, text: string, y: number, height: number): TextLabel
	local l = Instance.new("TextLabel")
	l.BackgroundTransparency = 1
	l.Position = UDim2.fromScale(0.06, y)
	l.Size = UDim2.fromScale(0.88, height)
	l.Font = Enum.Font.GothamBold
	l.TextColor3 = Color3.new(1, 1, 1)
	l.TextStrokeTransparency = 0.5 -- legible sobre el vídeo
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

-- Icono blanco sobre transparente (UIIcons): se tiñe con ImageColor3.
local function icon(image: Instance, id: string)
	local i = image :: ImageLabel | ImageButton
	i.BackgroundTransparency = 1
	i.Image = id
	i.ScaleType = Enum.ScaleType.Fit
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
	body.Rotation = LOWERED_TILT
	body.Size = UDim2.fromScale(0.4, 0.75) -- el alto manda (75 % de pantalla); el ancho lo fija el aspect ratio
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
	screen.BackgroundColor3 = Color3.new(0, 0, 0)
	screen.Parent = body
	round(screen, 0.06)

	-- El vídeo va debajo de todo lo demás (ZIndex 0) y ocupa la pantalla entera.
	local video = Instance.new("Frame")
	video.Name = "Video"
	video.BackgroundTransparency = 1
	video.Size = UDim2.fromScale(1, 1)
	video.ZIndex = 0
	video.Parent = screen

	-- Detalles para que se lea como un móvil: notch, barra de progreso y barra inferior.
	local notch = Instance.new("Frame")
	notch.BackgroundColor3 = Color3.new(0, 0, 0)
	notch.Position = UDim2.fromScale(0.35, 0.012)
	notch.Size = UDim2.fromScale(0.3, 0.025)
	notch.Parent = screen
	round(notch, 1)
	local progress = Instance.new("Frame")
	progress.BackgroundColor3 = Color3.new(1, 1, 1)
	progress.BackgroundTransparency = 0.6
	progress.BorderSizePixel = 0
	progress.Position = UDim2.fromScale(0, 0.925)
	progress.Size = UDim2.fromScale(1, 0.005)
	progress.Parent = screen
	local progressFill = progress:Clone()
	progressFill.BackgroundTransparency = 0
	progressFill.Position = UDim2.fromScale(0, 0)
	progressFill.Size = UDim2.fromScale(0, 1)
	progressFill.Parent = progress
	local nav = Instance.new("Frame")
	nav.Name = "Nav"
	nav.BackgroundColor3 = Color3.new(0, 0, 0)
	nav.BackgroundTransparency = 0.4
	nav.BorderSizePixel = 0
	nav.Position = UDim2.fromScale(0, 0.93)
	nav.Size = UDim2.fromScale(1, 0.06)
	nav.Parent = screen
	for i, id in { UIIcons.NavHome, UIIcons.NavSearch, UIIcons.NavCreate, UIIcons.NavInbox, UIIcons.NavProfile } do
		local item = Instance.new("ImageLabel")
		item.Position = UDim2.fromScale((i - 1) * 0.2, 0.15)
		item.Size = UDim2.fromScale(0.2, 0.7)
		icon(item, id)
		item.Parent = nav
	end

	local user = label(screen, "", 0.78, 0.05)
	local caption = label(screen, "", 0.84, 0.05)
	caption.Font = Enum.Font.Gotham
	caption.Size = UDim2.fromScale(0.88, 0.08) -- hasta dos líneas
	caption.TextWrapped = true
	caption.TextYAlignment = Enum.TextYAlignment.Top
	local heart = Instance.new("ImageButton")
	heart.Name = "Heart"
	heart.AutoButtonColor = false -- el color lo decide el estado del like
	heart.Position = UDim2.fromScale(0.7, 0.55)
	heart.Size = UDim2.fromScale(0.26, 0.08)
	icon(heart, UIIcons.Heart)
	heart.Parent = screen
	local likeCount = label(screen, "", 0.63, 0.04)
	likeCount.Name = "LikeCount"
	likeCount.Position = UDim2.fromScale(0.7, 0.63)
	likeCount.Size = UDim2.fromScale(0.26, 0.04)
	likeCount.TextXAlignment = Enum.TextXAlignment.Center

	local hint = label(gui, `[{Config.PHONE_KEY.Name}] Mirar el móvil`, 0, 0.04)
	hint.AnchorPoint = Vector2.new(0, 1)
	hint.Position = UDim2.fromScale(0.03, 0.53)
	hint.Size = UDim2.fromScale(0.25, 0.04)
	hint.TextStrokeTransparency = 0.4

	local blur = Instance.new("BlurEffect") -- solo afecta al mundo 3D, no a la interfaz
	blur.Size = 0
	blur.Parent = workspace.CurrentCamera

	local raised = false
	local current = 1
	local liked: { [number]: boolean } = {}
	local player: any = nil -- ClipPlayer del clip en pantalla
	local built: { [number]: any } = {}

	local function render()
		local clip = Clips[current]
		user.Text = `@{clip.user}`
		caption.Text = clip.caption
		local like = PhoneRules.likeView(liked[current] == true, clip.likes)
		heart.Image = like.image
		heart.ImageColor3 = Color3.fromRGB(like.color[1], like.color[2], like.color[3])
		likeCount.Text = ClipPlayer.format(like.count)
		if not player or player.clip ~= clip then
			if player then
				player:setAudible(false)
				player.root.Visible = false -- oculto no se dibuja ni se anima
			end
			-- Se guardan las escenas ya construidas: volver a un clip no repite la construcción.
			-- shortcut: con 6 clips (~100 piezas cada uno) caben todos; con muchos más, guardar solo los vecinos.
			player = built[current] or ClipPlayer.new(video, clip)
			built[current] = player
			player.root.Visible = true
			player.t0 = os.clock() -- como en TikTok, el clip empieza de cero al volver
			player.lastT = -1
			player:setAudible(raised)
		end
	end

	local function scroll(direction: number)
		current = PhoneRules.wrap(current, direction, #Clips)
		render()
	end

	local function toggleLike()
		liked[current] = not liked[current]
		render()
	end

	local function setRaised(value: boolean)
		raised = value
		hint.Visible = not value
		TweenService:Create(body, TWEEN, {
			Position = if value then RAISED else LOWERED,
			Rotation = if value then 0 else LOWERED_TILT,
		}):Play()
		TweenService:Create(blur, TWEEN, { Size = if value then Config.PHONE_BLUR else 0 }):Play()
		if player then
			player:setAudible(value)
		end
	end

	ContextActionService:BindAction("TogglePhone", function(_, state)
		if state == Enum.UserInputState.Begin then
			setRaised(not raised)
		end
		return Enum.ContextActionResult.Sink
	end, true, Config.PHONE_KEY, Enum.KeyCode.ButtonY)
	ContextActionService:SetImage("TogglePhone", UIIcons.Phone)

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

	-- Bajado, el móvil asoma pequeño e inclinado: basta animarlo a 15 fps para que siga vivo y
	-- ahorramos ~3/4 de los step y del redibujado del ViewportFrame. Subido, cada frame.
	local nextStep = 0
	RunService.RenderStepped:Connect(function()
		local now = os.clock()
		if player and PhoneRules.shouldStep(raised, now, nextStep) then
			nextStep = PhoneRules.nextStep(now)
			player:step(now)
			progressFill.Size = UDim2.fromScale(player:progress(), 1)
		end
	end)

	render()
	gui.Parent = playerGui

	-- Precarga los iconos y avisa en Output si alguno no carga (se vería en blanco).
	task.spawn(function()
		local images = {}
		for _, id in UIIcons do
			table.insert(images, id)
		end
		ContentProvider:PreloadAsync(images, function(id, status)
			if status ~= Enum.AssetFetchStatus.Success then
				warn(`[Phone] no se pudo cargar el icono {id}`)
			end
		end)
	end)
	return setRaised -- lo usa ClipBench para medir con el móvil subido y bajado
end

return Phone
