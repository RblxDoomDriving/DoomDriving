--!strict
-- Punto de entrada del cliente. Solo controles, cámara e interfaz.
local ContextActionService = game:GetService("ContextActionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)
local DevPanel = require(script.DevPanel)
local Drive = require(script.Drive)
local Look = require(script.Look)
local Effects = require(script.Effects)
local Hud = require(script.Hud)
local Phone = require(script.Phone)

print(`[DoomDriving] Cliente iniciado (v{Config.VERSION})`)

local player = Players.LocalPlayer
local playerGui = player:WaitForChild("PlayerGui") :: PlayerGui

local remotes = ReplicatedStorage:WaitForChild("Remotes")
local runEvent = remotes:WaitForChild("RunEvent") :: RemoteEvent
local likeEvent = remotes:WaitForChild("Like") :: RemoteEvent
local watchEvent = remotes:WaitForChild("Watch") :: RemoteEvent
local buyUpgrade = remotes:WaitForChild("BuyUpgrade") :: RemoteFunction
local resetEvent = remotes:WaitForChild("Reset") :: RemoteEvent

-- Cámara interior (primera persona): la plantilla del coche empieza en la de persecución y cambia de modo
-- con su BindableEvent CycleCameraMode; se cambia una vez por coche (luego recuerda el modo).
-- A veces la plantilla pierde su cámara (el coche llegó con el jugador ya sentado, o el coche anterior se
-- apagó después de encender el nuevo): si vas sentado sin su cámara 1,5 s, te levantas y el servidor te
-- vuelve a sentar (Run lo hace cada 0,1 s), lo que la reactiva.
local cameraSet: { [Instance]: boolean } = setmetatable({}, { __mode = "k" }) :: any
task.spawn(function()
	local wrongSince: number? = nil
	while true do
		task.wait(0.25)
		local character = player.Character
		local humanoid = if character then character:FindFirstChildOfClass("Humanoid") else nil
		local seat = if humanoid then humanoid.SeatPart else nil
		local car = if seat then seat.Parent else nil
		local cycle = if car then car:FindFirstChild("CycleCameraMode", true) else nil
		if not humanoid or not car or not cycle or not cycle:IsA("BindableEvent") then
			wrongSince = nil
		elseif workspace.CurrentCamera.CameraType == Enum.CameraType.Scriptable then
			wrongSince = nil
			if not cameraSet[car] then
				cameraSet[car] = true
				for _ = 1, Config.CAR_CAMERA_CYCLES do
					cycle:Fire()
				end
			end
		else
			wrongSince = wrongSince or os.clock()
			if os.clock() - (wrongSince :: number) > 1.5 then
				wrongSince = nil
				humanoid:ChangeState(Enum.HumanoidStateType.GettingUp)
			end
		end
	end
end)

local function onCharacter(character: Model)
	local humanoid = character:WaitForChild("Humanoid") :: Humanoid
	humanoid:SetStateEnabled(Enum.HumanoidStateType.Jumping, false) -- saltar te saca del coche
end
if player.Character then
	task.spawn(onCharacter, player.Character)
end
player.CharacterAdded:Connect(onCharacter)

DevPanel.start(playerGui)
Drive.start()
Look.start()
Effects.start(playerGui)
Hud.start(
	playerGui,
	function(id)
		local ok, result = pcall(buyUpgrade.InvokeServer, buyUpgrade, id)
		return ok and result == true
	end,
	Effects.speed,
	function()
		resetEvent:FireServer()
	end
)

-- Interfaz de la plantilla del coche: sin nitro, sin cambiar de cámara ni salir, y sin su velocímetro
-- (el HUD ya da km/h). Se clona en PlayerGui al subir al coche.
playerGui.ChildAdded:Connect(function(gui)
	if gui.Name == "SpeedometerGui" and gui:IsA("ScreenGui") then
		gui.Enabled = false
	elseif gui.Name == "ControlsGui" or gui.Name == "TouchGui" then
		for _, name in { "NitroFrame", "CameraFrame", "ExitFrame", "NitroButton", "Misc" } do
			local item = gui:FindFirstChild(name, true)
			if item and item:IsA("GuiObject") then
				item.Visible = false
			end
		end
	end
end)
Phone.start(playerGui, function()
	likeEvent:FireServer()
end, function()
	watchEvent:FireServer()
end)

ContextActionService:BindAction("Shop", function(_, state)
	if state == Enum.UserInputState.Begin then
		Hud.toggleShop()
	end
	return Enum.ContextActionResult.Sink
end, true, Config.SHOP_KEY)
ContextActionService:SetTitle("Shop", "🛒")
ContextActionService:BindAction("ResetCar", function(_, state)
	if state == Enum.UserInputState.Begin then
		resetEvent:FireServer()
	end
	return Enum.ContextActionResult.Sink
end, true, Config.RESET_KEY)
ContextActionService:SetTitle("ResetCar", "↺")

local PINK = Color3.fromRGB(255, 70, 160)
local YELLOW = Color3.fromRGB(255, 210, 60)

-- Mensajes del servidor. Solo se muestran: nada de aquí da monedas ni vidas.
runEvent.OnClientEvent:Connect(function(kind: string, ...)
	local args = { ... }
	if kind == "State" then
		Hud.setState(args[1])
	elseif kind == "Profile" then
		Hud.setProfile(args[1], args[2], args[3])
	elseif kind == "Hit" then
		Hud.hit(args[1], args[2])
		Effects.shake(1.2)
	elseif kind == "NearMiss" then
		Hud.popup(`¡CASI! +{args[1]} 💰`, PINK)
		Effects.shake(0.35)
	elseif kind == "Like" then
		Hud.popup(`❤ +{args[1]} 💰`, YELLOW)
	elseif kind == "RunStart" then
		Hud.runStart(args[1])
	elseif kind == "RunOver" then
		Hud.runOver(args[1])
	elseif kind == "Revived" then
		Hud.revived(args[1])
	elseif kind == "Banked" then
		Hud.banked(args[1])
	elseif kind == "Delivery" then
		Hud.setTarget(args[1])
		Phone.setOrder(`📦 {args[2]}`)
	elseif kind == "Delivered" then
		Hud.popup(`📦 ¡ENTREGADO! +{args[1]} 💰 +{args[2]}s`, YELLOW)
		Effects.shake(0.3)
	elseif kind == "Watched" then
		Hud.popup(`▶ +{args[1]} pts`, PINK)
	end
end)
