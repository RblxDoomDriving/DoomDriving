--!strict
-- Interfaz: vidas, distancia, combo, monedas, velocidad, avisos, pantalla de fin de ruta y tienda.
-- Todo lo que muestra viene del servidor; los botones solo piden cosas (el servidor decide).
local MarketplaceService = game:GetService("MarketplaceService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")

local Config = require(ReplicatedStorage.Shared.Config)
local Stats = require(ReplicatedStorage.Shared.Stats)

local Hud = {}

local YELLOW = Color3.fromRGB(255, 210, 60)
local PINK = Color3.fromRGB(255, 70, 160)
local RED = Color3.fromRGB(255, 60, 60)
local WHITE = Color3.new(1, 1, 1)
local PANEL = Color3.fromRGB(18, 16, 28)
local FONT = Enum.Font.FredokaOne

local gui: ScreenGui
local hearts: TextLabel
local distance: TextLabel -- ahora muestra los puntos
local timer: TextLabel
local arrow: TextLabel
local target: Vector3? = nil
local beacon: Part? = nil
local combo: TextLabel
local coinsLabel: TextLabel
local speedLabel: TextLabel
local flash: Frame
local results: Frame
local resultsBody: TextLabel
local resultsTitle: TextLabel
local reviveButton: TextButton
local shop: Frame
local shopRows: { [string]: { level: TextLabel, button: TextButton } } = {}

local bank = 0
local runCoins = 0
local upgrades: { [string]: number } = {}
local buyUpgrade: (string) -> boolean

local function text(
	parent: Instance,
	value: string,
	size: UDim2,
	pos: UDim2,
	color: Color3,
	anchor: Vector2?
): TextLabel
	local l = Instance.new("TextLabel")
	l.BackgroundTransparency = 1
	l.Size = size
	l.Position = pos
	l.AnchorPoint = anchor or Vector2.zero
	l.Font = FONT
	l.TextScaled = true
	l.TextColor3 = color
	l.Text = value
	local stroke = Instance.new("UIStroke")
	stroke.Thickness = 2.5
	stroke.Color = Color3.new(0, 0, 0)
	stroke.Transparency = 0.2
	stroke.Parent = l
	l.Parent = parent
	return l
end

local function button(parent: Instance, value: string, size: UDim2, pos: UDim2, color: Color3): TextButton
	local b = Instance.new("TextButton")
	b.Size = size
	b.Position = pos
	b.BackgroundColor3 = color
	b.Font = FONT
	b.TextScaled = true
	b.TextColor3 = WHITE
	b.Text = value
	b.AutoButtonColor = true
	b.Modal = true -- en primera persona libera el ratón mientras el botón está visible
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0.25, 0)
	corner.Parent = b
	local pad = Instance.new("UIPadding")
	pad.PaddingTop = UDim.new(0.15, 0)
	pad.PaddingBottom = UDim.new(0.15, 0)
	pad.Parent = b
	b.Parent = parent
	return b
end

local function panel(size: UDim2): Frame
	local f = Instance.new("Frame")
	f.AnchorPoint = Vector2.new(0.5, 0.5)
	f.Position = UDim2.fromScale(0.5, 0.5)
	f.Size = size
	f.BackgroundColor3 = PANEL
	f.BackgroundTransparency = 0.08
	f.Visible = false
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0.04, 0)
	corner.Parent = f
	local stroke = Instance.new("UIStroke")
	stroke.Color = PINK
	stroke.Thickness = 3
	stroke.Parent = f
	f.Parent = gui
	return f
end

local function pop(label: GuiObject)
	local base = label.Size
	label.Size = UDim2.new(base.X.Scale * 1.25, base.X.Offset, base.Y.Scale * 1.25, base.Y.Offset)
	TweenService:Create(label, TweenInfo.new(0.25, Enum.EasingStyle.Back), { Size = base }):Play()
end

local function refreshCoins()
	coinsLabel.Text = `💰 {bank + runCoins}`
end

local function refreshShop()
	for _, u in Stats.UPGRADES do
		local row = shopRows[u.id]
		local level = upgrades[u.id] or 0
		row.level.Text = string.rep("■", level) .. string.rep("□", u.max - level)
		local cost = Stats.cost(u.id, level)
		if not cost then
			row.button.Text = "MÁX"
			row.button.BackgroundColor3 = Color3.fromRGB(80, 80, 90)
		else
			row.button.Text = `{cost} 💰`
			row.button.BackgroundColor3 = if bank >= cost
				then Color3.fromRGB(40, 180, 90)
				else Color3.fromRGB(90, 60, 70)
		end
	end
end

local function buildShop()
	shop = panel(UDim2.fromScale(0.5, 0.75))
	text(shop, "TIENDA", UDim2.fromScale(0.6, 0.1), UDim2.fromScale(0.2, 0.03), YELLOW)
	local close = button(shop, "X", UDim2.fromScale(0.08, 0.08), UDim2.fromScale(0.9, 0.03), RED)
	close.Activated:Connect(function()
		shop.Visible = false
	end)

	for i, u in Stats.UPGRADES do
		local y = 0.15 + (i - 1) * 0.11
		text(shop, u.name, UDim2.fromScale(0.3, 0.055), UDim2.fromScale(0.04, y), WHITE).TextXAlignment =
			Enum.TextXAlignment.Left
		local desc = text(
			shop,
			u.desc,
			UDim2.fromScale(0.4, 0.04),
			UDim2.fromScale(0.04, y + 0.055),
			Color3.fromRGB(190, 190, 210)
		)
		desc.TextXAlignment = Enum.TextXAlignment.Left
		local level = text(shop, "", UDim2.fromScale(0.2, 0.06), UDim2.fromScale(0.46, y + 0.01), PINK)
		local buy = button(shop, "", UDim2.fromScale(0.26, 0.08), UDim2.fromScale(0.7, y), Color3.fromRGB(40, 180, 90))
		buy.Activated:Connect(function()
			if buyUpgrade(u.id) then
				pop(level)
			end
		end)
		shopRows[u.id] = { level = level, button = buy }
	end

	-- Robux: solo los productos configurados en Config
	local robux = {}
	if Config.PRODUCTS.Coins500 ~= 0 then
		table.insert(robux, { label = "+500 💰", id = Config.PRODUCTS.Coins500, pass = false })
	end
	if Config.PRODUCTS.Coins2500 ~= 0 then
		table.insert(robux, { label = "+2500 💰", id = Config.PRODUCTS.Coins2500, pass = false })
	end
	if Config.GAMEPASS_X2 ~= 0 then
		table.insert(robux, { label = "x2 MONEDAS", id = Config.GAMEPASS_X2, pass = true })
	end
	for i, item in robux do
		local b = button(
			shop,
			`{item.label}  R$`,
			UDim2.fromScale(0.28, 0.08),
			UDim2.fromScale(0.04 + (i - 1) * 0.31, 0.88),
			Color3.fromRGB(0, 150, 90)
		)
		b.Activated:Connect(function()
			if item.pass then
				MarketplaceService:PromptGamePassPurchase(Players.LocalPlayer, item.id)
			else
				MarketplaceService:PromptProductPurchase(Players.LocalPlayer, item.id)
			end
		end)
	end
	refreshShop()
end

local function buildResults()
	results = panel(UDim2.fromScale(0.42, 0.6))
	resultsTitle = text(results, "¡TE ESTRELLASTE!", UDim2.fromScale(0.9, 0.16), UDim2.fromScale(0.05, 0.04), RED)
	resultsBody = text(results, "", UDim2.fromScale(0.8, 0.45), UDim2.fromScale(0.1, 0.22), WHITE)
	resultsBody.TextYAlignment = Enum.TextYAlignment.Top
	reviveButton = button(
		results,
		"REVIVIR  R$",
		UDim2.fromScale(0.42, 0.14),
		UDim2.fromScale(0.05, 0.78),
		Color3.fromRGB(0, 150, 90)
	)
	reviveButton.Activated:Connect(function()
		MarketplaceService:PromptProductPurchase(Players.LocalPlayer, Config.PRODUCTS.Revive)
	end)
	local shopButton = button(
		results,
		"TIENDA",
		UDim2.fromScale(0.42, 0.14),
		UDim2.fromScale(0.53, 0.78),
		Color3.fromRGB(120, 60, 200)
	)
	shopButton.Activated:Connect(function()
		Hud.toggleShop()
	end)
end

function Hud.start(playerGui: PlayerGui, buy: (string) -> boolean, getSpeed: () -> number, onReset: () -> ())
	buyUpgrade = buy
	gui = Instance.new("ScreenGui")
	gui.Name = "Hud"
	gui.ResetOnSpawn = false
	gui.IgnoreGuiInset = true
	gui.DisplayOrder = 5

	hearts = text(gui, "", UDim2.fromScale(0.3, 0.06), UDim2.fromScale(0.5, 0.02), RED, Vector2.new(0.5, 0))
	distance = text(gui, "0 pts", UDim2.fromScale(0.3, 0.09), UDim2.fromScale(0.5, 0.08), WHITE, Vector2.new(0.5, 0))
	timer = text(gui, "⏱ 60", UDim2.fromScale(0.15, 0.06), UDim2.fromScale(0.02, 0.03), YELLOW)
	timer.TextXAlignment = Enum.TextXAlignment.Left
	-- Flecha hacia el pedido (con la distancia), bajo los puntos
	arrow = text(gui, "", UDim2.fromScale(0.2, 0.06), UDim2.fromScale(0.5, 0.22), YELLOW, Vector2.new(0.5, 0))
	combo = text(gui, "", UDim2.fromScale(0.25, 0.05), UDim2.fromScale(0.5, 0.17), PINK, Vector2.new(0.5, 0))
	coinsLabel = text(gui, "💰 0", UDim2.fromScale(0.2, 0.06), UDim2.fromScale(0.98, 0.03), YELLOW, Vector2.new(1, 0))
	coinsLabel.TextXAlignment = Enum.TextXAlignment.Right
	speedLabel = text(gui, "0 km/h", UDim2.fromScale(0.2, 0.08), UDim2.fromScale(0.98, 0.96), WHITE, Vector2.new(1, 1))
	speedLabel.TextXAlignment = Enum.TextXAlignment.Right
	-- Botones (en móvil son la única forma: la plantilla del coche oculta los botones táctiles de Roblox)
	local shopButton = button(
		gui,
		`🛒 Tienda [{Config.SHOP_KEY.Name}]`,
		UDim2.fromScale(0.13, 0.05),
		UDim2.fromScale(0.85, 0.1),
		PANEL
	)
	shopButton.Activated:Connect(function()
		Hud.toggleShop()
	end)
	local resetButton = button(
		gui,
		`↺ Recolocar [{Config.RESET_KEY.Name}]`,
		UDim2.fromScale(0.13, 0.05),
		UDim2.fromScale(0.85, 0.16),
		PANEL
	)
	resetButton.Activated:Connect(onReset)

	flash = Instance.new("Frame")
	flash.Size = UDim2.fromScale(1, 1)
	flash.BackgroundColor3 = RED
	flash.BackgroundTransparency = 1
	flash.BorderSizePixel = 0
	flash.Parent = gui

	buildResults()
	buildShop()
	gui.Parent = playerGui

	RunService.RenderStepped:Connect(function()
		speedLabel.Text = `{math.floor(getSpeed() * Config.STUD_TO_METER * 3.6)} km/h`
		local camera = workspace.CurrentCamera
		if target then
			local rel = camera.CFrame:PointToObjectSpace(target)
			local angle = math.deg(math.atan2(rel.X, -rel.Z))
			local meters = math.floor((target - camera.CFrame.Position).Magnitude * Config.STUD_TO_METER)
			arrow.Text = `{if math.abs(angle) < 30 then "⬆" elseif angle > 0 then "➡" else "⬅"} 📦 {meters} m`
		else
			arrow.Text = ""
		end
	end)
end

function Hud.popup(value: string, color: Color3)
	local label = text(
		gui,
		value,
		UDim2.fromScale(0.3, 0.06),
		UDim2.fromScale(0.5 + (math.random() - 0.5) * 0.2, 0.32),
		color,
		Vector2.new(0.5, 0.5)
	)
	pop(label)
	local tween = TweenService:Create(label, TweenInfo.new(1.1), {
		Position = label.Position - UDim2.fromScale(0, 0.08),
		TextTransparency = 1,
	})
	tween:Play()
	tween.Completed:Connect(function()
		label:Destroy()
	end)
end

-- Nuevo pedido: flecha en el HUD y columna de luz en el punto de entrega (solo la ve este jugador).
function Hud.setTarget(pos: Vector3)
	target = pos
	if not beacon then
		local b = Instance.new("Part")
		b.Name = "DeliveryBeacon"
		b.Anchored = true
		b.CanCollide = false
		b.CanQuery = false
		b.CanTouch = false
		b.CastShadow = false
		b.Shape = Enum.PartType.Cylinder
		b.Size = Vector3.new(300, Config.DELIVERY_RADIUS * 1.2, Config.DELIVERY_RADIUS * 1.2)
		b.Material = Enum.Material.Neon
		b.Color = YELLOW
		b.Transparency = 0.55
		b.Parent = workspace
		beacon = b
	end
	(beacon :: Part).CFrame = CFrame.new(pos + Vector3.new(0, 150, 0)) * CFrame.Angles(0, 0, math.rad(90))
end

function Hud.setState(state: { [string]: any })
	hearts.Text = string.rep("❤", math.max(state.lives, 0))
	hearts.TextTransparency = if state.invulnerable and os.clock() % 0.3 < 0.15 then 0.6 else 0
	distance.Text = `{state.score} pts`
	timer.Text = `⏱ {state.time}`
	timer.TextColor3 = if state.time <= 10 then RED else YELLOW
	runCoins = state.coins
	refreshCoins()
	local newCombo = if state.combo > 0 then `COMBO x{string.format("%.1f", state.mult)}` else ""
	if newCombo ~= combo.Text and newCombo ~= "" then
		pop(combo)
	end
	combo.Text = newCombo
end

function Hud.setProfile(coins: number, levels: { [string]: number }, _best: number)
	bank = coins
	upgrades = levels
	refreshCoins()
	refreshShop()
end

function Hud.hit(kind: string, lives: number)
	flash.BackgroundTransparency = 0.35
	TweenService:Create(flash, TweenInfo.new(0.5), { BackgroundTransparency = 1 }):Play()
	local messages = { car = "¡CHOQUE!", ped = "¡ATROPELLO!", wall = "¡PUM!", fall = "¡AL VACÍO!" }
	Hud.popup(`{messages[kind] or "¡GOLPE!"}  -1 ❤`, RED)
	hearts.Text = string.rep("❤", math.max(lives, 0))
	pop(hearts)
end

function Hud.runStart(lives: number)
	results.Visible = false
	runCoins = 0
	hearts.Text = string.rep("❤", lives)
	Hud.popup("¡REPARTE Y SCROLLEA!", YELLOW)
end

function Hud.runOver(summary: { [string]: any })
	resultsTitle.Text = if summary.reason == "time" then "¡SE ACABÓ EL TIEMPO!" else "¡TE ESTRELLASTE!"
	resultsBody.Text = `Puntos: {summary.score}   Récord: {math.max(summary.best, summary.score)}\n`
		.. `Entregas: {summary.deliveries}   Vídeos: {summary.videos}\n`
		.. `Likes: {summary.likes}   Casi-choques: {summary.nearMisses}\nMonedas: +{summary.coins} 💰`
	reviveButton.Visible = summary.canRevive == true
	results.Visible = true
	pop(results)
end

function Hud.revived(lives: number)
	results.Visible = false
	hearts.Text = string.rep("❤", lives)
	Hud.popup("¡REVIVIDO!", YELLOW)
end

function Hud.banked(amount: number)
	Hud.popup(`+{amount} 💰 guardadas`, YELLOW)
end

function Hud.toggleShop()
	shop.Visible = not shop.Visible
	if shop.Visible then
		refreshShop()
	end
end

return Hud
